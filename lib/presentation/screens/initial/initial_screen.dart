import 'package:acti_mobile/configs/storage.dart';
import 'package:acti_mobile/data/models/profile_model.dart';
import 'package:acti_mobile/domain/api/auth/auth_api.dart';
import 'package:acti_mobile/domain/api/profile/profile_api.dart';
import 'package:acti_mobile/domain/firebase/firebase.dart';
import 'package:acti_mobile/domain/firebase/notification/notification.dart';
import 'package:acti_mobile/domain/services/map_optimization_service.dart';
import 'package:acti_mobile/presentation/screens/auth/select_input/select_input_screen.dart';
import 'package:acti_mobile/presentation/screens/main/main_screen.dart';
import 'package:acti_mobile/presentation/screens/main/main_screen_provider.dart';
import 'package:acti_mobile/presentation/screens/onbording/onboardings_screen.dart';
import 'package:acti_mobile/presentation/widgets/loader_widget.dart';
import 'package:flutter/material.dart';
import 'dart:developer' as developer;
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';
import 'package:acti_mobile/domain/repositories/categories_repository.dart';
import 'package:get_it/get_it.dart';
import 'package:acti_mobile/presentation/screens/main/guest_main_screen.dart';
import '../../../domain/websocket/websocket.dart';
import 'package:acti_mobile/domain/services/token_refresh_service.dart';  

class InitialScreen extends StatefulWidget {
  final bool isFromGuest;

  const InitialScreen({super.key, this.isFromGuest = false});

  @override
  State<InitialScreen> createState() => _InitialScreenState();
}

class _InitialScreenState extends State<InitialScreen> {
  ProfileModel? profile;
  final MapOptimizationService _mapOptimizationService =
      MapOptimizationService();

  Future<void> _requestLocationPermission() async {
    developer.log('Запрос разрешения геолокации', name: 'INITIAL_SCREEN');

    // Проверяем, включена ли служба геолокации
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) return;

      // Показываем диалог с просьбой включить геолокацию
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('Геолокация отключена'),
            content: const Text(
                'Для работы приложения необходимо включить геолокацию в настройках устройства.'),
            actions: <Widget>[
              TextButton(
                child: const Text('OK'),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
            ],
          );
        },
      );
      return;
    }

    // Проверяем текущие разрешения
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      // Запрашиваем разрешение
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (!mounted) return;

        // Показываем диалог о том, что разрешение отклонено
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Доступ к геолокации отклонен'),
              content: const Text(
                  'Для корректной работы приложения необходим доступ к геолокации.'),
              actions: <Widget>[
                TextButton(
                  child: const Text('OK'),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
              ],
            );
          },
        );
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      if (!mounted) return;

      // Показываем диалог о том, что разрешение отклонено навсегда
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('Доступ к геолокации отклонен'),
            content: const Text(
                'Для корректной работы приложения необходим доступ к геолокации. Пожалуйста, включите его в настройках устройства.'),
            actions: <Widget>[
              TextButton(
                child: const Text('OK'),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
            ],
          );
        },
      );
      return;
    }

    developer.log('Разрешение на геолокацию получено', name: 'INITIAL_SCREEN');
  }

  @override
  void initState() {
    super.initState();
    initialize();
  }

  Future<void> initialize() async {
    print('STEP A'); 
    await CategoriesRepository().init();
    
    final storage = GetIt.I<SecureStorageService>();
    // Запуск автообновления токена
    await TokenRefreshService().start();
    try {
      print('STEP B');
      await _requestLocationPermission();

      debugPrint('🌀 APP START: access=${(await storage.getAccessToken())?.substring(0,10)} '
               'refresh=${(await storage.getRefreshToken())?.substring(0,10)} '
               'verified=${await storage.isUserVerified()}');

      print('STEP C');
      final accessToken = await storage.getAccessToken();

      if (accessToken != null) {
        await connectToOnlineStatus(accessToken).catchError((e) {
          developer.log('Ошибка при подключении к WebSocket: $e',
              name: 'INITIAL_SCREEN');
        });
        profile = await ProfileApi().getProfile();
        debugPrint('👤 profile is ${profile == null ? "NULL" : "NOT NULL"}');
      }

      if (!mounted) return;

      await Future.delayed(Duration(seconds: 1));

      if (!mounted) return;

      if (profile != null) {
        await storage.setUserId(profile!.id);
        await storage.setUserVerified(profile!.isEmailVerified);
        if (profile!.categories.isNotEmpty) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const MainScreen()),
            (route) => false,
          );
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const OnboardingsScreen()),
          );
        }
        await FirebaseApi().initNotifications();
        await NotificationService().initNotification();
        await FirebaseApi().setupInteractedMessage();
      } else {
        if (widget.isFromGuest) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const SelectInputScreen()),
          );
          return;
        }

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const GuestMainScreen()),
        );
      }
    } catch (e, st) {
      /// детальный лог с трассировкой
      developer.log(
        'Ошибка инициализации: $e',
        name: 'INITIAL_SCREEN',
        error: e,
        stackTrace: st,
      );


      // ─── решаем, нужно ли чистить токены ───
      bool needClean = false;
      final msg = e.toString().toLowerCase();
      
      // 1) если исключение содержит поле/геттер response.statusCode (например, DioException)
      try {
        final dynamic resp = (e as dynamic).response;
        if (resp != null && resp.statusCode is int) {
          final code = resp.statusCode as int;
          needClean = code == 401 || code == 403;
        }
      } catch (_) {/* игнорируем */ }
      
      // 2) текстовые эвристики — на случай обычной Exception/FormatException
      if (needClean) {
        needClean = msg.contains('401') ||
                    msg.contains('403') ||
                    msg.contains('invalid token') ||
                    msg.contains('unauthorized') ||
                    msg.contains('not authenticated') ||
                    (msg.contains('token') && msg.contains('not enough segments'));
      }

      if (needClean) {
        debugPrint('🗑 DELETE TOKENS (auth error)');
        await storage.deleteAll();
      
        if (!mounted) return;
        // при реальной проблеме авторизации ведём на ввод телефона
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => SelectInputScreen()),
        );
        return;
      // debugPrint('🗑 DELETE ALL TOKENS called!');
      // await storage.deleteAll();
      // Navigator.push(
      //   context,
      //   MaterialPageRoute(builder: (_) {
      //     debugPrint('👉 Переход на OnboardingsScreen с профилем: ${profile!.toJson()}');
      //     return const OnboardingsScreen();
      //   }),
      // );
      }
    }

    debugPrint('⚠️  Ошибка не авторизационная – остаёмся в приложении');
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Consumer<MainScreenProvider>(
        builder: (context, provider, child) {
          return const Center(
            child: LoaderWidget(),
          );
        },
      ),
    );
  }
}