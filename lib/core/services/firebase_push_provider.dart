
import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'notification_service.dart';

class FirebasePushProvider implements PushNotificationProvider {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  StreamSubscription<RemoteMessage>? _foreground;
  StreamSubscription<RemoteMessage>? _opened;
  StreamSubscription<String>? _refresh;

  final StreamController<String> _tokens =
  StreamController<String>.broadcast();

  final StreamController<BearCordNotification> _messages =
  StreamController<BearCordNotification>.broadcast();

  final StreamController<BearCordNotification> _openedMessages =
  StreamController<BearCordNotification>.broadcast();

  static BearCordNotification _map(RemoteMessage message) {
    return BearCordNotification(
      title: message.notification?.title ??
          message.data['title']?.toString() ??
          'BearCord',
      body: message.notification?.body ??
          message.data['body']?.toString() ??
          '',
      data: Map<String, dynamic>.from(message.data),
    );
  }

  @override
  Future<void> requestPermission() async {

    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    debugPrint(
      '🐻 BearCord notification permission: ${settings.authorizationStatus}',
    );

    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  @override
  Future<String?> getToken() async {
    debugPrint('🐻 BearCord getToken() CALLED');
    try {
      if (Platform.isIOS) {
        final apnsToken = await _messaging.getAPNSToken();

        debugPrint(
          '🐻 BearCord APNs token available: ${apnsToken != null}',
        );

        if (apnsToken == null) {
          debugPrint('⚠️ APNs token is not available yet.');
          return null;
        }
      }
      debugPrint('🐻 BearCord requesting push token...');
      final token = await _messaging.getToken();

      debugPrint('📱 BearCord APNS: ${await _messaging.getAPNSToken()}');
      debugPrint('📱 BearCord FCM: $token');

      debugPrint(
        '🐻 BearCord FCM token available: ${token != null}',
      );

      return token;
    } catch (error) {
      debugPrint('❌ BearCord FCM token error: $error');
      return null;
    }
  }

  @override
  Stream<String> get onTokenRefresh => _tokens.stream;

  @override
  Stream<BearCordNotification> get onMessage => _messages.stream;

  @override
  Stream<BearCordNotification> get onMessageOpened => _openedMessages.stream;

  @override
  Future<void> initialize() async {
    debugPrint('🐻 FCM INIT: started');

    _foreground = FirebaseMessaging.onMessage.listen((message) {
      debugPrint('🐻 BearCord foreground message received');
      _messages.add(_map(message));
    });

    _opened = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      debugPrint('🐻 BearCord notification opened');
      _openedMessages.add(_map(message));
    });

    _refresh = _messaging.onTokenRefresh.listen((token) {
      debugPrint('🐻 BearCord FCM token refreshed');
      _tokens.add(token);
    });

    debugPrint('🐻 FCM INIT: listeners registered');

    // Не блокируем инициализацию Push из-за getInitialMessage.
    unawaited(_loadInitialMessage());

    debugPrint('🐻 FCM INIT: completed');
  }

  Future<void> _loadInitialMessage() async {
    try {
      debugPrint('🐻 FCM: checking initial message');

      final initial = await _messaging
          .getInitialMessage()
          .timeout(const Duration(seconds: 5));

      if (initial != null) {
        debugPrint('🐻 BearCord launched from notification');
        _openedMessages.add(_map(initial));
      } else {
        debugPrint('🐻 FCM: no initial message');
      }
    } catch (error, stackTrace) {
      debugPrint('❌ FCM initial message error: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  @override
  Future<void> dispose() async {
    await _foreground?.cancel();
    await _opened?.cancel();
    await _refresh?.cancel();

    await _tokens.close();
    await _messages.close();
    await _openedMessages.close();
  }
}
