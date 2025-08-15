import 'dart:convert';
import 'dart:io';
import 'package:acti_mobile/domain/api/auth/auth_api.dart';
import 'package:acti_mobile/domain/api/chat/chat_api.dart';
import 'package:acti_mobile/domain/firebase/notification/notification.dart';
import 'package:acti_mobile/main.dart';
import 'package:acti_mobile/main.dart' show isAppInForeground;
import 'package:acti_mobile/navigation/app_router_delegate.dart';
import 'package:acti_mobile/presentation/screens/chats/chat_detail/chat_detail_screen.dart';
import 'package:acti_mobile/presentation/screens/main/main_screen.dart';
import 'package:acti_mobile/presentation/screens/maps/public_user/event/event_detail_screen.dart';
import 'package:acti_mobile/presentation/screens/maps/public_user/screen/public_user_screen.dart';
import 'package:acti_mobile/presentation/screens/profile/my_events/detail/event_detail_home_screen.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:acti_mobile/configs/storage.dart';
import 'package:acti_mobile/presentation/screens/profile/my_events/requests/event_request_loader_screen.dart';
import 'package:flutter/scheduler.dart'; 

class FirebaseApi {
  final firebaseMessaging = FirebaseMessaging.instance;
  Map<String, dynamic>? _lastPushData; // 🆕 Добавляем кеш для PUSH
  bool _hasHandledPush = false;

  Future<void> initNotifications() async {
    String? token;
    NotificationSettings settings = await firebaseMessaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );
    print('Firebase permission status: ${settings.authorizationStatus}');

    if (Platform.isIOS) {
      // Ждем получения APNS токена
      await Future.delayed(Duration(seconds: 3));
      
      // Пытаемся получить FCM токен после установки APNS токена
      token = await firebaseMessaging.getToken();
      print('Firebase FCM token for iOS: $token');
      
      // Если не получили FCM токен, пробуем получить APNS токен
      if (token == null) {
        token = await firebaseMessaging.getAPNSToken();
        print('Firebase APNS token: $token');
      }
    } else {
      token = await firebaseMessaging.getToken();
      print('Firebase FCM token: $token');
    }

    if (token != null) {
      print('Sending token to server: $token');
      try {
        await AuthApi().sendFcmToken(token);
        print('Token sent successfully');
      } catch (e) {
        print('Error sending token: $e');
      }
    } else {
      print('Failed to get token');
    }

    await firebaseMessaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
    print('User granted permission: ${settings.authorizationStatus}');
  }

  Future<void> setupInteractedMessage() async {
    // Get any messages which caused the application to open from
    // a terminated state.
    RemoteMessage? initialMessage =
        await FirebaseMessaging.instance.getInitialMessage();

    // If the message also contains a data property with a "type" of "chat",
    // navigate to a chat screen
    // if (initialMessage != null) {
    //   _handleMessage(initialMessage);
    // }
    if (initialMessage != null) {
      _handleMessageFromData(initialMessage.data);
    }

    // Also handle any interaction when the app is in the background via a
    // Stream listener
    // FirebaseMessaging.onMessageOpenedApp.listen(_handleMessage);
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      final data = message.data.isNotEmpty ? message.data : (_lastPushData ?? {});
      _handleMessageFromData(data); // используем новый метод
    });

    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      print('📩 PUSH RECEIVED IN FOREGROUND: ${message.data}');
      final data = message.data;
      _lastPushData = data; // 🧠 Сохраняем последний PUSH

      // 🧠 Автонавигация, если PUSH — это заявки
      final isRequests = data['type'] == 'event_requests' &&
                        data['event_id'] != null &&
                        data['is_organizer'] == 'true';

      if (isRequests) {
        if (isAppInForeground) {
          print('🔕 App is in foreground, not navigating to requests screen');
          // Просто покажем уведомление
          await NotificationService().showListingsNotification(
            message.notification?.title ?? '',
            message.notification?.body ?? '',
            jsonEncode(data),
          );
        } else {
          print('🚀 App in background or terminated, navigating to requests');
          await _handleMessageFromData(data);
        }
        return;
      }

      // if (isRequests) {
      //   await _handleMessageFromData(data);
      //   return;
      // }

      // иначе просто показываем пуш
      await NotificationService().showListingsNotification(
        message.notification?.title ?? '',
        message.notification?.body ?? '',
        jsonEncode(data),
      );

      // await NotificationService().showListingsNotification(
      //   message.notification?.title ?? '',
      //   message.notification?.body ?? '',
      //   jsonEncode(message.data),
      // );

      // 🧠 Добавляем ручную обработку только если ещё не обрабатывали
      // if (!_hasHandledPush) {
      //   _hasHandledPush = true;
      //   await _handleMessageFromData(message.data);
      // }
    });
      // await NotificationService().showListingsNotification(
      //   message.notification!.title!,
      //   message.notification!.body!,
      //   jsonEncode(message.data),
      // );

      // ❌ не вызываем _handleMessage, чтобы не было двойного перехода
    
    // FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
    //   // показываем уведомление
    //   await NotificationService().showListingsNotification(
    //     message.notification!.title!,
    //     message.notification!.body!,
    //     jsonEncode(message.data),
    //   );

    //   // после показа — обрабатываем переход с проверкой accessToken
    //   // await _handleMessage(message);
    // });   
  }

  Future<bool> _ensureValidAccessToken() async {
      final storage = SecureStorageService();
      final access  = await storage.getAccessToken();

      print('🔍 CHECK accessToken: $access');

      if (access == null) {
        print('⚠️ No accessToken found');
        return false;     
      }                    // совсем нет
      
      final expired = AuthApi().isJwtExpired(access);   
      print('⏳ Token expired: $expired');
              // метод ↓ ниже
      if (!expired) {
        print('✅ Token is valid, no refresh needed');
        return true;
      }
      // пробуем refresh
      try {
        final refreshed = await AuthApi().authRefreshToken();
        print('🔄 Token refreshed: ${refreshed != null}');

        return refreshed != null;
      } catch (e) {
        print('🚫 Refresh failed: $e');
        return false;
      }
    }

    void _redirectToAuth() {
      navigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/auth',                       // ← свой route на экран входа
        (route) => false,
      );
    }
  
  Future<void> handleMessageExternally(RemoteMessage message) async {
  await _handleMessageFromData(message.data); // вызывает тот же приватный метод, что и раньше
}

  Future<void> _handleMessageFromData(Map<String, dynamic> decoded) async {
    _hasHandledPush = false;

    print('🔔 HANDLING PUSH DATA: $decoded');

    final ok = await _ensureValidAccessToken();
    if (!ok) {
      _redirectToAuth();
      return;
    }

    final navigator = navigatorKey.currentState;
    if (navigator == null) return;

    String? eventId = decoded['event_id'];
    String? chatId = decoded["chat_id"];
    String? userId = decoded["user_id"];
    String? isOrganizer = decoded["is_organizer"];
    String? type = decoded["type"];

    if (type == "event_requests" && eventId != null && isOrganizer == "true") {
      navigator.push(
        MaterialPageRoute(
          builder: (_) => EventRequestLoaderScreen(
            eventId: eventId,
            initialTabIndex: 0,
          ),
        ),
        // (route) => false,
      );
      return;
    }

    if (chatId != null) {
      navigator.push(MaterialPageRoute(
        builder: (_) => ChatDetailScreen(interlocutorChatId: chatId),
      ));
      return;
    }

    if (eventId != null) {
      if (isOrganizer == "true") {
        navigator.push(MaterialPageRoute(
          builder: (_) => EventDetailHomeScreen(eventId: eventId),
        ));
      } else {
        navigator.push(MaterialPageRoute(
          builder: (_) => EventDetailScreen(eventId: eventId),
        ));
      }
      return;
    }

    if (userId != null) {
      navigator.push(MaterialPageRoute(
        builder: (_) => PublicUserScreen(userId: userId),
      ));
      return;
    }

    navigator.push(MaterialPageRoute(
      builder: (_) => MainScreen(initialIndex: 0),
    ));
  }
  
  Future<void> _handleMessage(RemoteMessage message) async {
    print('🔔 PUSH RECEIVED: ${message.data}');

    final ok = await _ensureValidAccessToken();
    print('🔐 TOKEN IS VALID: $ok');

    if (!ok) {
      print('❌ TOKEN INVALID, redirecting to auth');
      _redirectToAuth();
      return;
    }

    final decoded = message.data;
    String? eventId = decoded['event_id'];
    String? chatId = decoded["chat_id"];
    String? userId = decoded["user_id"];
    String? isOrganizer = decoded["is_organizer"];
    String? type = decoded["type"];


    final navigator = navigatorKey.currentState;

    if (navigator == null) return;
    // 🟢 1. Event Requests (заявки)
    if (type == "event_requests" && eventId != null && isOrganizer == "true") {
      navigator.push(
        MaterialPageRoute(
          builder: (_) => EventRequestLoaderScreen(
            eventId: eventId,
            initialTabIndex: 0,
          ),
        ),
        // (route) => false,
      );
      return;
    }

    // 🔵 2. Chat
    if (chatId != null) {
      navigator.push(
        MaterialPageRoute(
          builder: (_) => ChatDetailScreen(
            interlocutorChatId: chatId,
          ),
        ),
      );
      return;
    }

    // 🟡 3. Event (по умолчанию)
    if (eventId != null) {
      if (isOrganizer == "true") {
        navigator.push(
          MaterialPageRoute(
            builder: (_) => EventDetailHomeScreen(eventId: eventId),
          ),
        );
      } else {
        navigator.push(
          MaterialPageRoute(
            builder: (_) => EventDetailScreen(eventId: eventId),
          ),
        );
      }
      return;
    }

    // 🔴 4. User profile
    if (userId != null) {
      navigator.push(
        MaterialPageRoute(
          builder: (_) => PublicUserScreen(userId: userId),
        ),
      );
      return;
    }

    // ⚪ 5. Главная
    navigator.push(
      MaterialPageRoute(
        builder: (_) => MainScreen(initialIndex: 0),
      ),
    );
  }
}