
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'dart:io';

import 'firebase_options.dart';

import 'config/app_theme.dart';
import 'config/app_localizations.dart';
import 'core/providers/auth_provider.dart';
import 'core/services/deep_link_service.dart';
import 'core/services/app_preferences.dart';
import 'core/services/notification_service.dart';
import 'core/services/firebase_push_provider.dart';
import 'core/api/api_client.dart';
import 'core/utils/media_url.dart';
import 'features/rooms/providers/rooms_provider.dart';

import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/register_screen.dart';
import 'features/auth/screens/service_auth_screen.dart';

import 'features/rooms/screens/rooms_screen.dart';
import 'features/chat/screens/chat_screen.dart';
import 'features/chat/screens/call_screen.dart';

// ============================================================
// FIREBASE BACKGROUND HANDLER
// ============================================================

@pragma('vm:entry-point')
Future<void> bearCordFirebaseBackgroundHandler(
    RemoteMessage message,
    ) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  debugPrint(
    'BearCord background push: ${message.messageId}',
  );
}

// ============================================================
// GLOBAL KEYS
// ============================================================

final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
GlobalKey<ScaffoldMessengerState>();

final GlobalKey<NavigatorState> navigatorKey =
GlobalKey<NavigatorState>();

// ============================================================
// MAIN
// ============================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase — не блокируем запуск, если платформа не сконфигурирована.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    FirebaseMessaging.onBackgroundMessage(
      bearCordFirebaseBackgroundHandler,
    );
  } catch (e) {
    debugPrint('BearCord: Firebase init skipped: $e');
  }

  // LiveKit — тоже не должен ронять запуск.
  try {
    await lk.LiveKitClient.initialize();
  } catch (e) {
    debugPrint('BearCord: LiveKit init skipped: $e');
  }

  // Preferences
  await AppPreferences.initialize();

  AppTheme.themeNotifier.value = AppPreferences.theme;
  AppStrings.languageNotifier.value = AppPreferences.language;

  runApp(
    ProviderScope(
      child: BearCordApp(),
    ),
  );
}

// ============================================================
// APP
// ============================================================

class BearCordApp extends ConsumerStatefulWidget {
  BearCordApp({super.key});

  @override
  ConsumerState<BearCordApp> createState() => _BearCordAppState();
}

// ============================================================
// APP STATE
// ============================================================

class _BearCordAppState extends ConsumerState<BearCordApp> {
  DeepLinkService? _deepLinkService;

  bool _deepLinksInitialized = false;
  bool _pushInitializationAttempted = false;

  int? _registeredPushUserId;

  @override
  void initState() {
    super.initState();

    _configureNotificationHooks();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initDeepLinks();
    });
  }

  // ============================================================
  // PUSH NOTIFICATION CALLBACKS
  // ============================================================

  void _configureNotificationHooks() {
    final notifications = NotificationService.instance;

    notifications.onToken = (token) async {
      if (!Platform.isIOS && !Platform.isAndroid) return;

      await _registerPushToken(token);
    };

    notifications.onForegroundMessage = (message) {
      if (message.data['type'] == 'incoming_call' ||
          message.data['call_id'] != null) {
        _openIncomingCallFromPush(message.data);
        return;
      }

      final title = message.title.trim();
      final body = message.body.trim();

      final text = [
        title,
        body,
      ].where((part) => part.isNotEmpty).join(' · ');

      if (text.isNotEmpty) {
        scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text(text),
          ),
        );
      }
    };

    notifications.onNotificationOpened = (message) {
      if (message.data['type'] == 'incoming_call' ||
          message.data['call_id'] != null) {
        _openIncomingCallFromPush(message.data);
        return;
      }

      final roomCode = message.data['room_code']?.toString();

      if (roomCode != null && roomCode.isNotEmpty) {
        navigatorKey.currentState?.pushNamed(
          '/chat',
          arguments: roomCode,
        );
      }
    };
  }

  // ============================================================
  // OPEN INCOMING CALL
  // ============================================================

  void _openIncomingCallFromPush(
      Map<String, dynamic> data,
      ) {
    final user = ref.read(authProvider).user;

    final callId = data['call_id']?.toString() ?? '';

    final peerId = int.tryParse(
      '${data['from_user_id']}',
    ) ??
        0;

    if (user == null || callId.isEmpty || peerId <= 0) return;

    if (DirectCallScreen.activeCallId == callId) return;

    final navigator = navigatorKey.currentState;

    if (navigator == null) return;

    String? peerAvatar = MediaUrl.resolve(data['from_avatar']?.toString());
    if (peerAvatar == null && peerId > 0) {
      for (final room in ref.read(roomsProvider).rooms) {
        if (room.participant?.id == peerId &&
            room.participant?.avatar?.trim().isNotEmpty == true) {
          peerAvatar = MediaUrl.resolve(room.participant!.avatar);
          break;
        }
        for (final participant in room.participants) {
          if (participant.id == peerId &&
              participant.avatar?.trim().isNotEmpty == true) {
            peerAvatar = MediaUrl.resolve(participant.avatar);
            break;
          }
        }
        if (peerAvatar != null) break;
      }
    }

    navigator.push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => DirectCallScreen(
          currentUserId: user.id,
          peerId: peerId,
          peerName: data['from_nick']?.toString().isNotEmpty == true
              ? data['from_nick'].toString()
              : 'Пользователь',
          peerAvatar: peerAvatar,
          callId: callId,
          media: data['media']?.toString() == 'video'
              ? 'video'
              : 'audio',
          incoming: true,
        ),
      ),
    );
  }

  // ============================================================
  // REGISTER PUSH TOKEN
  // ============================================================

  Future<void> _registerPushToken(String token) async {
    if ((!Platform.isIOS && !Platform.isAndroid) || token.isEmpty) {
      return;
    }

    final userId = ref.read(authProvider).user?.id;

    if (userId == null) return;

    final api = ApiClient();

    try {
      await api.registerPushDevice(
        token: token,
        platform: Platform.isIOS ? 'ios' : 'android',
      );

      _registeredPushUserId = userId;

      debugPrint(
        'BearCord FCM device registered for user $userId',
      );
    } catch (error) {
      debugPrint(
        'BearCord FCM token registration failed: $error',
      );
    } finally {
      api.dispose();
    }
  }

  // ============================================================
  // INITIALIZE FIREBASE PUSH
  // ============================================================

  Future<void> _initializeFirebasePush() async {
    if (_pushInitializationAttempted || !mounted) return;

    _pushInitializationAttempted = true;

    if (!Platform.isIOS && !Platform.isAndroid) return;

    try {
      // Firebase is already initialized in main().
      await NotificationService.instance.attachProvider(
        FirebasePushProvider(),
      );



      debugPrint(
        'BearCord Firebase Messaging initialized',
      );
    } catch (error) {
      debugPrint(
        'BearCord Firebase initialization failed: $error',
      );
    }
  }

  // ============================================================
  // INIT DEEP LINKS
  // ============================================================

  Future<void> _initDeepLinks() async {
    if (_deepLinksInitialized || !mounted) return;

    _deepLinksInitialized = true;

    final container = ProviderScope.containerOf(context);

    final service = DeepLinkService(
      navigatorKey: navigatorKey,
      container: container,
    );

    service.onAuthRequest = _handleServiceAuth;

    _deepLinkService = service;

    await service.init();
  }

  // ============================================================
  // SERVICE AUTH
  // ============================================================

  Future<void> _handleServiceAuth(
      String authDataUrl,
      ) async {
    final authState = ref.read(authProvider);

    if (!authState.isAuthenticated ||
        authState.user == null) {
      debugPrint(
        '❌ BearCord Auth: пользователь не авторизован',
      );

      navigatorKey.currentState?.pushNamed('/login');

      return;
    }

    final user = authState.user!;

    debugPrint(
      '🐻 BearCord Auth: запрос авторизации сервиса',
    );

    debugPrint('👤 User ID: ${user.id}');
    debugPrint('👤 Login: ${user.login}');
    debugPrint('👤 Nick: ${user.nick}');
    debugPrint('🔗 Auth data: $authDataUrl');

    await navigatorKey.currentState?.push(
      MaterialPageRoute(
        builder: (context) => ServiceAuthScreen(
          authDataUrl: authDataUrl,
          userId: user.id,
          username: user.login,
          avatarUrl: user.displayAvatar,
        ),
      ),
    );
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _deepLinkService?.dispose();

    super.dispose();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    if (!authState.isAuthenticated) {
      _registeredPushUserId = null;
    } else if (!_pushInitializationAttempted) {
      WidgetsBinding.instance.addPostFrameCallback(
            (_) => _initializeFirebasePush(),
      );
    } else if (NotificationService.instance.currentToken != null &&
        _registeredPushUserId != authState.user?.id) {
      final token =
      NotificationService.instance.currentToken!;

      WidgetsBinding.instance.addPostFrameCallback(
            (_) => _registerPushToken(token),
      );
    }

    return ValueListenableBuilder<String>(
      valueListenable: AppStrings.languageNotifier,
      builder: (context, languageKey, _) {
        return ValueListenableBuilder<String>(
          valueListenable: AppTheme.themeNotifier,
          builder: (context, themeKey, _) {
            return MaterialApp(
              title: 'BearCord',

              debugShowCheckedModeBanner: false,

              theme: AppTheme.forName(themeKey),

              // GLOBAL KEYS

              navigatorKey: navigatorKey,
              scaffoldMessengerKey: scaffoldMessengerKey,

              // HOME

              home: authState.isLoading
                  ? Scaffold(
                body: Center(
                  child: CircularProgressIndicator(),
                ),
              )
                  : authState.isAuthenticated
                  ? RoomsScreen()
                  : LoginScreen(),

              // ROUTES

              routes: {
                '/login': (context) => LoginScreen(),
                '/register': (context) => RegisterScreen(),
                '/rooms': (context) => RoomsScreen(),
              },

              // GENERATED ROUTES

              onGenerateRoute: (settings) {
                if (settings.name == '/chat') {
                  final code =
                      settings.arguments as String? ?? '';

                  return MaterialPageRoute(
                    builder: (context) => ChatScreen(
                      code: code,
                    ),
                  );
                }

                return null;
              },
            );
          },
        );
      },
    );
  }
}
