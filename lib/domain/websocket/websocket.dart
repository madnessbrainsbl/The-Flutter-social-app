import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';
import 'dart:developer' as developer;
import 'package:acti_mobile/configs/constants.dart'; // API & buildWsUrl

WebSocketChannel? onlineChannelSocket;
AllChatWebSocketService? globalAllChatWebSocketService;
List<ChatWebSocketService> globalChatWebSocketServices = [];

Future<void> connectToOnlineStatus(String accessToken) async {
  try {
    // assert(WS_API.startsWith('ws://') || WS_API.startsWith('wss://'),
    //     'WS_API must be a valid WebSocket URI');

    // final uri = Uri.parse('$WS_API/ws/v1/users/status?token=$accessToken');
    final uri = Uri.parse(buildWsUrl('/ws/v1/users/status', token: accessToken));
    developer.log('Подключение к WebSocket: $uri', name: 'WEBSOCKET');

    final socket = WebSocketChannel.connect(uri);
    onlineChannelSocket = socket;

    await socket.ready;
    developer.log('WebSocket подключен успешно', name: 'WEBSOCKET');
  } catch (e, stackTrace) {
    developer.log('Ошибка при подключении к WebSocket: $e',
        name: 'WEBSOCKET', error: e, stackTrace: stackTrace);
    rethrow;
  }
}

/// Закрывает все активные WebSocket соединения
void closeAllWebSocketConnections() {
  try {
    // Закрываем соединение статуса онлайн
    if (onlineChannelSocket != null) {
      onlineChannelSocket!.sink.close();
      onlineChannelSocket = null;
      developer.log('Закрыто соединение статуса онлайн', name: 'WEBSOCKET');
    }
    
    // Закрываем глобальный сервис всех чатов
    if (globalAllChatWebSocketService != null) {
      globalAllChatWebSocketService!.dispose();
      globalAllChatWebSocketService = null;
      developer.log('Закрыт глобальный сервис всех чатов', name: 'WEBSOCKET');
    }
    
    // Закрываем все индивидуальные чаты
    for (var chatService in globalChatWebSocketServices) {
      try {
        chatService.dispose();
      } catch (e) {
        developer.log('Ошибка при закрытии чата: $e', name: 'WEBSOCKET');
      }
    }
    globalChatWebSocketServices.clear();
    developer.log('Закрыты все индивидуальные чаты', name: 'WEBSOCKET');
    
  } catch (e) {
    developer.log('Ошибка при закрытии WebSocket соединений: $e', name: 'WEBSOCKET');
  }
}

class ChatWebSocketService {
  final String chatId;
  final String token;
  bool _isListening = false;
  bool _typingSent = false; // true, если «печатает…» уже отправлено

  final _typingController = StreamController<void>.broadcast();
  final _controller = StreamController<String>.broadcast();
  
  String? typingUserId;
  DateTime? typingTimestamp;

  Stream<void> get typingStream => _typingController.stream;
  Stream<String> get stream => _controller.stream;


  late WebSocketChannel channel;

  ChatWebSocketService({
    required this.chatId,
    required this.token,
  }) {
    try {
      final uri = Uri.parse(buildWsUrl('/ws/v1/chats/$chatId/ws', token: token));
      developer.log('Подключение к WebSocket чата: $uri', name: 'WEBSOCKET');
      channel = WebSocketChannel.connect(uri);
      _listenToIncomingMessages();
      channel.ready.then((_) {
        developer.log('WebSocket чата подключен успешно', name: 'WEBSOCKET');
      }).catchError((e) {
        developer.log('Ошибка при подключении к WebSocket чата: $e',
            name: 'WEBSOCKET');
      });
      
      // Добавляем в глобальный список для отслеживания
      globalChatWebSocketServices.add(this);
    } catch (e) {
      developer.log('Ошибка при создании WebSocket чата: $e',
          name: 'WEBSOCKET');
      rethrow;
    }
  }

  /// Отправка сообщения
  void sendMessage(String message) {
    try {
      channel.sink.add(message);
      developer.log('Сообщение отправлено: $message', name: 'WEBSOCKET');
    } catch (e) {
      developer.log('Ошибка при отправке сообщения: $e', name: 'WEBSOCKET');
      rethrow;
    }
  }

  /// Печатаю
  void sendTyping() {
    if (_typingSent) return;
    _typingSent = true;

    final payload = jsonEncode({
      'type': 'typing',
      // 'event_type': 'typing',
      // 'chat_id': chatId,
    });

    channel.sink.add(payload);
    developer.log('📤 typing отправлен: $payload');
  }


  void _listenToIncomingMessages() {
    if (_isListening) return;
    _isListening = true;

    channel.stream.listen((data) {
      try {
        _controller.add(data);

        final decoded = jsonDecode(data);
        final type = decoded['type'];

        if (type == 'user_typing') {
          typingUserId = decoded['user_id'];
          typingTimestamp = DateTime.now();
          _typingController.add(null);
        }

        // Можно обрабатывать другие типы: new_message, user_joined и т.д.

      } catch (e) {
        developer.log('Ошибка при обработке входящего сообщения: $e', name: 'WEBSOCKET');
      }
    });
  }

  void sendStopTyping() {
    if (!_typingSent) return;
    _typingSent = false;

    final payload = jsonEncode({
      'type': 'chat_activity',
        // 'event_type': 'stop_typing',
        // 'chat_id': chatId,
    });

    channel.sink.add(payload);
    developer.log('📤 stop_typing отправлен: $payload');
  }

  /// Помечаем сообщения в *этом* чате прочитанными
  /// [upToMsgId] – ID последнего сообщения, которое вы действительно видели.
  void markRead(String upToMsgId) {
    final data = {
      'type'   : 'mark_read',   // ← или 'read' – как указано в вашем бек-энде
      'chat_id': chatId,
      'up_to'  : upToMsgId,
    };
    try {
      channel.sink.add(jsonEncode(data));
      developer.log('mark_read $chatId → $upToMsgId', name: 'WEBSOCKET');
    } catch (e) {
      developer.log('Ошибка mark_read: $e', name: 'WEBSOCKET');
      rethrow;
    }
  }
  /// Онлайн
  void sendOnline() {
    Map<String, String> data = {'type': 'user_joined'};
    try {
      channel.sink.add(jsonEncode(data));
      developer.log('печатаю');
    } catch (e) {
      developer.log('Ошибка печатаю');
      rethrow;
    }
  }

  /// Закрытие соединения
  void dispose() {
    try {
      channel.sink.close();
      globalChatWebSocketServices.remove(this);
      developer.log('WebSocket один соединение закрыто', name: 'WEBSOCKET');
    } catch (e) {
      developer.log('Ошибка при закрытии один WebSocket соединения: $e',
          name: 'WEBSOCKET');
    }
  }
}

class AllChatWebSocketService {
  final String token;
  late WebSocketChannel _channel;
  final _controller = StreamController<String>.broadcast();
  Timer? _reconnectTimer;
  bool _isDisposed = false;

  static AllChatWebSocketService? _instance;
  static String? _lastToken;
  

  factory AllChatWebSocketService({required String token}) {
    // Если уже есть экземпляр и он не был dispose, возвращаем его
    if (_instance != null && !_instance!._isDisposed && _lastToken == token) {
      return _instance!;
    }
    // Если был dispose или другой токен — создаём новый
    _instance = AllChatWebSocketService._internal(token);
    _lastToken = token;
    return _instance!;
  }

  AllChatWebSocketService._internal(this.token) {
    _connect();
  }

  void _connect() {
    try {
      final uri = Uri.parse(buildWsUrl('/ws/v1/chats/activity/ws', token: token));
      developer.log('Подключение к WebSocket чатам: $uri', name: 'WEBSOCKET');

      _channel = WebSocketChannel.connect(uri);

      _channel.stream.listen(
        (data) {
          print("📡 WebSocket INCOMING: $data");
          _controller.add(data);
        },
        onDone: () {
          developer.log('WebSocket все закрыт', name: 'WEBSOCKET');
          _handleReconnectOrDispose();
        },
        onError: (error) {
          developer.log('Ошибка все WebSocket: $error', name: 'WEBSOCKET');
          _handleReconnectOrDispose();
        },
        cancelOnError: true,
      );
    } catch (e) {
      developer.log('Ошибка при создании WebSocket чатов: $e',
          name: 'WEBSOCKET');
      _handleReconnectOrDispose();
    }
  }

  void _handleReconnectOrDispose() {
    if (_isDisposed) return;
    // Сбросить синглтон, чтобы следующий вызов создал новый экземпляр
    _instance = null;
    _lastToken = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 5), () {
      if (!_isDisposed && token.isNotEmpty) {
        developer.log('Попытка переподключения (создание нового синглтона)...', name: 'WEBSOCKET');
        // Переподключаемся автоматически
        _instance = AllChatWebSocketService._internal(token);
        _lastToken = token;
      }
    });
  }

  /// Поток входящих сообщений
  Stream<String> get stream => _controller.stream;

  void sendMessage(String message) {
    try {
      _channel.sink.add(message);
      developer.log('Сообщение отправлено: $message', name: 'WEBSOCKET');
    } catch (e) {
      developer.log('Ошибка при отправке сообщения: $e', name: 'WEBSOCKET');
      _handleReconnectOrDispose();
      rethrow;
    }
  }

  void sendTyping() {
    try {
      _channel.sink.add(jsonEncode({'type': 'typing'}));
      developer.log('печатаю');
    } catch (e) {
      developer.log('Ошибка печатаю');
      _handleReconnectOrDispose();
      rethrow;
    }
  }

  void sendOnline() {
    try {
      _channel.sink.add(jsonEncode({'type': 'user_joined'}));
      developer.log('онлайн');
    } catch (e) {
      developer.log('Ошибка онлайн');
      _handleReconnectOrDispose();
      rethrow;
    }
  }

  bool get isClosed => _isDisposed;
  
  void dispose() {
    _isDisposed = true;
    _reconnectTimer?.cancel();
    try {
      _controller.close();
      _channel.sink.close();
      developer.log('WebSocket соединение закрыто', name: 'WEBSOCKET');
    } catch (e) {
      developer.log('Ошибка при закрытии WebSocket соединения: $e',
          name: 'WEBSOCKET');
    }
    // Сбросить синглтон
    _instance = null;
    _lastToken = null;
  }
}
