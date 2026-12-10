
import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../config/app_theme.dart';
import '../../../config/app_localizations.dart';

class LoginScreen extends ConsumerStatefulWidget {
  LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _loginController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoggingIn = false;
  bool _checkingConnection = true;
  bool _apiAvailable = false;
  bool _webSocketAvailable = false;

  int? _apiStatusCode;

  bool get _light => AppTheme.isLight;

  Color get _text => AppTheme.textPrimary;
  Color get _secondary => AppTheme.textSecondary;
  Color get _muted => AppTheme.textMuted;

  @override
  void initState() {
    super.initState();
    _checkConnection();
  }

  @override
  void dispose() {
    _loginController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _checkConnection() async {
    if (!mounted) return;

    setState(() {
      _checkingConnection = true;
      _apiStatusCode = null;
    });

    bool apiAvailable = false;
    bool webSocketAvailable = false;
    int? apiStatusCode;

    try {
      final client = HttpClient()
        ..connectionTimeout = Duration(seconds: 5);

      try {
        final request = await client
            .getUrl(Uri.parse(
          'https://hub.tailsbear.ru/bearcord/api/v2.php',
        ))
            .timeout(Duration(seconds: 5));

        final response = await request.close().timeout(
          Duration(seconds: 5),
        );

        apiStatusCode = response.statusCode;
        apiAvailable = response.statusCode > 0;

        debugPrint(
          'BearCord API response: HTTP ${response.statusCode}',
        );
      } finally {
        client.close(force: true);
      }
    } catch (error) {
      debugPrint('BearCord API недоступен: $error');
      apiAvailable = false;
    }

    try {
      final channel = WebSocketChannel.connect(
        Uri.parse('wss://hub.tailsbear.ru/bearcord/ws'),
      );

      await channel.ready.timeout(Duration(seconds: 5));
      webSocketAvailable = true;
      await channel.sink.close();
    } catch (error) {
      debugPrint('BearCord WebSocket недоступен: $error');
      webSocketAvailable = false;
    }

    if (!mounted) return;

    setState(() {
      _apiAvailable = apiAvailable;
      _webSocketAvailable = webSocketAvailable;
      _apiStatusCode = apiStatusCode;
      _checkingConnection = false;
    });
  }

  Future<void> _login() async {
    if (_isLoggingIn) return;

    final login = _loginController.text.trim();
    final password = _passwordController.text;

    if (login.isEmpty || password.isEmpty) {
      _showError(AppStrings.t('enter_credentials'));
      return;
    }

    setState(() => _isLoggingIn = true);

    final auth = ref.read(authProvider.notifier);
    final success = await auth.login(login, password);

    if (!mounted) return;

    setState(() => _isLoggingIn = false);

    if (success) {
      Navigator.pushReplacementNamed(context, '/rooms');
    } else {
      _showError(
        ref.read(authProvider).error ?? AppStrings.t('login_error'),
      );
    }
  }

  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.error_outline_rounded, color: Colors.white),
            SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppTheme.error.withValues(alpha: 0.95),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        margin: EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingConnection) {
      return _StatusScreen(
        child: _CheckingConnectionState(),
      );
    }

    if (_apiStatusCode == 403) {
      return _StatusScreen(
        child: _PossibleBanState(onRetry: _checkConnection),
      );
    }

    if (!_apiAvailable && !_webSocketAvailable) {
      return _StatusScreen(
        child: _NetworkErrorState(onRetry: _checkConnection),
      );
    }

    return _buildLoginScreen(context);
  }

  Widget _buildLoginScreen(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: AppTheme.background,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.background,
                    AppTheme.background,
                    AppTheme.background,
                  ],
                ),
              ),
            ),
          ),

          Positioned(
            top: -size.width * 0.25,
            right: -size.width * 0.2,
            child: _Glow(
              size: size.width * 0.7,
              color: AppTheme.primary.withValues(alpha: 0.13),
            ),
          ),

          Positioned(
            bottom: -size.width * 0.3,
            left: -size.width * 0.25,
            child: _Glow(
              size: size.width * 0.75,
              color: AppTheme.primary.withValues(alpha: 0.07),
            ),
          ),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 440),
                  child: AnimatedPadding(
                    duration: Duration(milliseconds: 200),
                    padding: EdgeInsets.only(
                      bottom: keyboardOpen ? 12 : 0,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedScale(
                          scale: keyboardOpen ? 0.85 : 1,
                          duration: Duration(milliseconds: 200),
                          child: Column(
                            children: [
                              Container(
                                width: 82,
                                height: 82,
                                decoration: BoxDecoration(
                                  color: AppTheme.primary.withValues(
                                    alpha: 0.12,
                                  ),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppTheme.primary.withValues(
                                      alpha: 0.25,
                                    ),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppTheme.primary.withValues(
                                        alpha: 0.12,
                                      ),
                                      blurRadius: 30,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(60),
                                    child: Image.asset(
                                      'assets/images/icon-512.png',
                                      width: 75,
                                      height: 75,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: 14),
                              Text(
                                'BearCord',
                                style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.7,
                                  color: _text,
                                ),
                              ),
                              SizedBox(height: 5),
                              Text(
                                AppStrings.t('welcome_back'),
                                style: TextStyle(
                                  fontSize: 14,
                                  color: _secondary,
                                ),
                              ),
                            ],
                          ),
                        ),

                        SizedBox(height: keyboardOpen ? 20 : 34),

                        ClipRRect(
                          borderRadius: BorderRadius.circular(30),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(
                              sigmaX: 22,
                              sigmaY: 22,
                            ),
                            child: Container(
                              padding: EdgeInsets.all(22),
                              decoration: BoxDecoration(
                                color: AppTheme.glass,
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(
                                  color: AppTheme.glassBorderStrong,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: _light ? 0.06 : 0.22,
                                    ),
                                    blurRadius: 40,
                                    offset: Offset(0, 18),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    AppStrings.t('login'),
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                      color: _text,
                                    ),
                                  ),
                                  SizedBox(height: 5),
                                  Text(
                                    AppStrings.t('sign_in_subtitle'),
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: _secondary,
                                    ),
                                  ),
                                  SizedBox(height: 22),

                                  _GlassTextField(
                                    controller: _loginController,
                                    label: AppStrings.t('username'),
                                    hint: AppStrings.t('enter_login'),
                                    icon: Icons.person_outline_rounded,
                                    textInputAction: TextInputAction.next,
                                  ),

                                  SizedBox(height: 13),

                                  _GlassTextField(
                                    controller: _passwordController,
                                    label: AppStrings.t('password'),
                                    hint: AppStrings.t('enter_password'),
                                    icon: Icons.lock_outline_rounded,
                                    obscureText: _obscurePassword,
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) => _login(),
                                    suffixIcon: IconButton(
                                      onPressed: () {
                                        setState(() {
                                          _obscurePassword =
                                          !_obscurePassword;
                                        });
                                      },
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: _muted,
                                      ),
                                    ),
                                  ),

                                  SizedBox(height: 20),

                                  _GlassButton(
                                    onPressed: _isLoggingIn ? null : _login,
                                    loading: _isLoggingIn,
                                    child: Text(
                                      AppStrings.t('login'),
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),

                                  SizedBox(height: 14),

                                  SizedBox(
                                    height: 48,
                                    child: TextButton(
                                      onPressed: _isLoggingIn
                                          ? null
                                          : () {
                                        Navigator.pushNamed(
                                          context,
                                          '/register',
                                        );
                                      },
                                      style: TextButton.styleFrom(
                                        foregroundColor: _secondary,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(16),
                                        ),
                                      ),
                                      child: Text(
                                        AppStrings.t('create_account'),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        SizedBox(height: 18),

                        Text(
                          'BearCord',
                          style: TextStyle(
                            fontSize: 12,
                            color: _muted,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusScreen extends StatelessWidget {
  final Widget child;

  _StatusScreen({required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: child,
    );
  }
}

class _CheckingConnectionState extends StatelessWidget {
  _CheckingConnectionState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.10),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppTheme.primary.withValues(alpha: 0.22),
              ),
            ),
            child: Center(
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppTheme.primary,
                ),
              ),
            ),
          ),
          SizedBox(height: 22),
          Text(
            'Подключение к BearCord',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Проверяем соединение с сервером...',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _PossibleBanState extends StatelessWidget {
  final VoidCallback onRetry;

  _PossibleBanState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return _ConnectionErrorContent(
      icon: Icons.block_rounded,
      title: 'Доступ ограничен',
      description:
      'Сервер BearCord вернул код 403.\n'
          'Возможно, доступ к серверу для вашего подключения ограничен '
          'или аккаунт заблокирован.',
      secondary:
      'Если вы считаете, что это ошибка, попробуйте повторить подключение.',
      onRetry: onRetry,
    );
  }
}

class _NetworkErrorState extends StatelessWidget {
  final VoidCallback onRetry;

  _NetworkErrorState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return _ConnectionErrorContent(
      icon: Icons.wifi_off_rounded,
      title: 'Нет подключения',
      description:
      'Не удалось подключиться к серверам BearCord.\n'
          'Проверьте подключение к интернету и попробуйте снова.',
      onRetry: onRetry,
    );
  }
}

class _ConnectionErrorContent extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final String? secondary;
  final VoidCallback onRetry;

  _ConnectionErrorContent({
    required this.icon,
    required this.title,
    required this.description,
    this.secondary,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: AppTheme.error.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.error.withValues(alpha: 0.22),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.error.withValues(alpha: 0.10),
                      blurRadius: 30,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Icon(
                  icon,
                  size: 48,
                  color: AppTheme.error,
                ),
              ),
              SizedBox(height: 26),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              SizedBox(height: 10),
              Text(
                description,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              if (secondary != null) ...[
                SizedBox(height: 12),
                Text(
                  secondary!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
              SizedBox(height: 28),
              SizedBox(
                height: 52,
                width: 190,
                child: ElevatedButton.icon(
                  onPressed: onRetry,
                  icon: Icon(Icons.refresh_rounded, size: 21),
                  label: Text(
                    'Повторить',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.black,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final bool obscureText;
  final TextInputAction textInputAction;
  final Widget? suffixIcon;
  final ValueChanged<String>? onSubmitted;

  _GlassTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.obscureText = false,
    this.textInputAction = TextInputAction.next,
    this.suffixIcon,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final text = AppTheme.textPrimary;
    final secondary = AppTheme.textSecondary;
    final muted = AppTheme.textMuted;

    return TextField(
      controller: controller,
      obscureText: obscureText,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      style: TextStyle(
        color: text,
        fontSize: 15,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(
          icon,
          size: 21,
          color: AppTheme.primary.withValues(alpha: 0.8),
        ),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: AppTheme.surface,
        labelStyle: TextStyle(color: secondary),
        hintStyle: TextStyle(color: muted),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: BorderSide(color: AppTheme.glassBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: BorderSide(color: AppTheme.glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: BorderSide(
            color: AppTheme.primary.withValues(alpha: 0.65),
            width: 1.5,
          ),
        ),
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final bool loading;

  _GlassButton({
    required this.onPressed,
    required this.child,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          gradient: LinearGradient(
            colors: [
              AppTheme.primary,
              AppTheme.primary.withValues(alpha: 0.82),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withValues(alpha: 0.20),
              blurRadius: 18,
              offset: Offset(0, 7),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.black,
            shadowColor: Colors.transparent,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(17),
            ),
          ),
          child: loading
              ? SizedBox(
            width: 21,
            height: 21,
            child: CircularProgressIndicator(
              strokeWidth: 2.3,
              color: Colors.black,
            ),
          )
              : child,
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  final double size;
  final Color color;

  _Glow({
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          boxShadow: [
            BoxShadow(
              color: color,
              blurRadius: size * 0.45,
              spreadRadius: size * 0.12,
            ),
          ],
        ),
      ),
    );
  }
}
