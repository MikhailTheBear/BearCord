
import 'dart:async';
import 'package:flutter/foundation.dart';

class BearCordNotification {
  final String title;
  final String body;
  final Map<String, dynamic> data;

  const BearCordNotification({
    required this.title,
    required this.body,
    this.data = const {},
  });
}

abstract class PushNotificationProvider {
  Future<void> requestPermission();
  Future<void> initialize();
  Future<String?> getToken();

  Stream<String> get onTokenRefresh;
  Stream<BearCordNotification> get onMessage;
  Stream<BearCordNotification> get onMessageOpened;

  Future<void> dispose();
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance =
  NotificationService._();

  PushNotificationProvider? _provider;

  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<BearCordNotification>? _messageSubscription;
  StreamSubscription<BearCordNotification>? _openedSubscription;

  Future<void> Function(String token)? onToken;
  void Function(BearCordNotification message)? onForegroundMessage;
  void Function(BearCordNotification message)? onNotificationOpened;

  String? _currentToken;

  bool _isAttaching = false;
  bool _permissionRequested = false;

  String? get currentToken => _currentToken;
  bool get isConfigured => _provider != null;

  Future<void> attachProvider(
      PushNotificationProvider provider,
      ) async {
    if (_isAttaching) {
      debugPrint('🐻 Push: initialization already in progress');
      return;
    }

    if (_provider == provider) {
      debugPrint('🐻 Push: provider already attached');
      return;
    }

    _isAttaching = true;

    try {
      debugPrint('🐻 Push: attachProvider started');

      await detachProvider();

      _provider = provider;

      _tokenSubscription = provider.onTokenRefresh.listen(
            (value) => unawaited(_acceptToken(value)),
      );

      _messageSubscription = provider.onMessage.listen(
            (message) => onForegroundMessage?.call(message),
      );

      _openedSubscription = provider.onMessageOpened.listen(
            (message) => onNotificationOpened?.call(message),
      );

      debugPrint('🐻 Push STEP 1: initialize');

      await provider.initialize();

      debugPrint('🐻 Push STEP 2: initialized');

      if (!_permissionRequested) {
        debugPrint('🐻 Push STEP 3: requesting permission');

        await provider.requestPermission();

        _permissionRequested = true;

        debugPrint('🐻 Push STEP 4: permission completed');
      } else {
        debugPrint('🐻 Push: permission already requested');
      }

      debugPrint('🐻 Push STEP 5: getting token');

      final token = await provider.getToken();

      debugPrint(
        '🐻 Push STEP 6: token result = ${token != null ? "available" : "null"}',
      );

      debugPrint(
        '🐻 Push: token result = ${token != null ? "available" : "null"}',
      );

      if (token != null && token.isNotEmpty) {
        await _acceptToken(token);
      }
    } catch (error, stackTrace) {
      debugPrint('❌ Push initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    } finally {
      _isAttaching = false;
    }
  }

  Future<void> requestPermission() async {
    final provider = _provider;

    if (provider == null || _permissionRequested) return;

    await provider.requestPermission();
    _permissionRequested = true;
  }

  Future<void> _acceptToken(String token) async {
    _currentToken = token;
    await onToken?.call(token);
  }

  Future<void> detachProvider() async {
    await _tokenSubscription?.cancel();
    await _messageSubscription?.cancel();
    await _openedSubscription?.cancel();

    _tokenSubscription = null;
    _messageSubscription = null;
    _openedSubscription = null;

    final old = _provider;
    _provider = null;

    if (old != null) {
      await old.dispose();
    }
  }
}
