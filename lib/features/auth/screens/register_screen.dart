
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../config/app_theme.dart';
import '../../../config/app_localizations.dart';
import '../../../core/providers/auth_provider.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _loginController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nickController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;

  Future<void> _register() async {
    final login = _loginController.text.trim();
    final nick = _nickController.text.trim();
    final password = _passwordController.text;

    if (login.isEmpty || nick.isEmpty || password.isEmpty) {
      _showError(AppStrings.t('fill_fields'));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final auth = ref.read(authProvider.notifier);

      final success = await auth.register(
        login: login,
        password: password,
        nick: nick,
      );

      if (!mounted) return;

      if (success) {
        Navigator.pushReplacementNamed(context, '/rooms');
      } else {
        final error = ref.read(authProvider).error;
        _showError(error ?? 'Ошибка регистрации');
      }
    } catch (e) {
      if (!mounted) return;
      _showError('Ошибка регистрации: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.error_outline_rounded, color: Colors.white),
            SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: AppTheme.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        margin: EdgeInsets.all(16),
      ),
    );
  }

  @override
  void dispose() {
    _loginController.dispose();
    _passwordController.dispose();
    _nickController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final horizontalPadding = size.width < 360 ? 16.0 : 24.0;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          _AeroBackground(),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                physics: BouncingScrollPhysics(),
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 430),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // LOGO
                      Container(
                        width: 82,
                        height: 82,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppTheme.primary.withValues(alpha: 0.10),
                          border: Border.all(
                            color: AppTheme.primary.withValues(alpha: 0.22),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.primary.withValues(alpha: 0.15),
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

                      SizedBox(height: 18),

                      Text(
                        'BearCord',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.8,
                          color: AppTheme.textPrimary,
                        ),
                      ),

                      SizedBox(height: 6),

                      Text(
                        AppStrings.t('create_account_title'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          color: AppTheme.textSecondary,
                        ),
                      ),

                      SizedBox(height: 28),

                      // GLASS CARD
                      ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(
                            sigmaX: 22,
                            sigmaY: 22,
                          ),
                          child: Container(
                            width: double.infinity,
                            padding: EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppTheme.glass,
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(
                                color: AppTheme.glassBorderStrong,
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: AppTheme.isLight ? 0.06 : 0.20,
                                  ),
                                  blurRadius: 35,
                                  offset: Offset(0, 16),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                _RegisterTextField(
                                  controller: _loginController,
                                  label: AppStrings.t('username'),
                                  hint: AppStrings.t('enter_login'),
                                  icon: Icons.person_outline_rounded,
                                  enabled: !_isLoading,
                                  textInputAction: TextInputAction.next,
                                  autocorrect: false,
                                  textCapitalization: TextCapitalization.none,
                                ),

                                SizedBox(height: 14),

                                _RegisterTextField(
                                  controller: _nickController,
                                  label: AppStrings.t('name'),
                                  hint: AppStrings.t('name_as_seen'),
                                  icon: Icons.badge_outlined,
                                  enabled: !_isLoading,
                                  textInputAction: TextInputAction.next,
                                ),

                                SizedBox(height: 14),

                                _RegisterTextField(
                                  controller: _passwordController,
                                  label: AppStrings.t('password'),
                                  hint: AppStrings.t('enter_password'),
                                  icon: Icons.lock_outline_rounded,
                                  enabled: !_isLoading,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) {
                                    if (!_isLoading) _register();
                                  },
                                  suffixIcon: IconButton(
                                    onPressed: () {
                                      setState(() {
                                        _obscurePassword = !_obscurePassword;
                                      });
                                    },
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                ),

                                SizedBox(height: 20),

                                // REGISTER BUTTON
                                SizedBox(
                                  width: double.infinity,
                                  height: 52,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(17),
                                      gradient: LinearGradient(
                                        colors: [
                                          AppTheme.primary,
                                          AppTheme.primary.withValues(
                                            alpha: 0.82,
                                          ),
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppTheme.primary.withValues(
                                            alpha: 0.18,
                                          ),
                                          blurRadius: 18,
                                          offset: Offset(0, 7),
                                        ),
                                      ],
                                    ),
                                    child: ElevatedButton(
                                      onPressed: _isLoading ? null : _register,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.transparent,
                                        foregroundColor: Colors.black,
                                        disabledBackgroundColor:
                                        Colors.transparent,
                                        disabledForegroundColor:
                                        Colors.black54,
                                        shadowColor: Colors.transparent,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(17),
                                        ),
                                      ),
                                      child: AnimatedSwitcher(
                                        duration: Duration(milliseconds: 180),
                                        child: _isLoading
                                            ? SizedBox(
                                          key: ValueKey('loading'),
                                          width: 22,
                                          height: 22,
                                          child:
                                          CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: Colors.black,
                                          ),
                                        )
                                            : Row(
                                          key: ValueKey('text'),
                                          mainAxisAlignment:
                                          MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.person_add_alt_1,
                                              size: 19,
                                            ),
                                            SizedBox(width: 8),
                                            Text(
                                              AppStrings.t(
                                                'create_account',
                                              ),
                                              style: TextStyle(
                                                fontWeight:
                                                FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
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

                      TextButton(
                        onPressed: _isLoading
                            ? null
                            : () {
                          Navigator.pushReplacementNamed(
                            context,
                            '/login',
                          );
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.textSecondary,
                        ),
                        child: Text(
                          AppStrings.t('already_have_account'),
                        ),
                      ),
                    ],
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

// ================================================================
// REGISTER TEXT FIELD
// ================================================================

class _RegisterTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final bool enabled;
  final bool obscureText;
  final bool autocorrect;
  final TextCapitalization textCapitalization;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffixIcon;

  _RegisterTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.enabled = true,
    this.obscureText = false,
    this.autocorrect = true,
    this.textCapitalization = TextCapitalization.sentences,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.suffixIcon,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      obscureText: obscureText,
      autocorrect: autocorrect,
      textCapitalization: textCapitalization,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      style: TextStyle(
        color: AppTheme.textPrimary,
        fontSize: 15,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(
          icon,
          color: AppTheme.primary.withValues(alpha: 0.85),
        ),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: AppTheme.surface,
        labelStyle: TextStyle(
          color: AppTheme.textSecondary,
        ),
        hintStyle: TextStyle(
          color: AppTheme.textMuted,
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: BorderSide(
            color: AppTheme.glassBorder,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: BorderSide(
            color: AppTheme.glassBorder,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: BorderSide(
            color: AppTheme.primary.withValues(alpha: 0.7),
            width: 1.5,
          ),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: BorderSide(
            color: AppTheme.glassBorder.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }
}

// ================================================================
// AERO BACKGROUND
// ================================================================

class _AeroBackground extends StatelessWidget {
  _AeroBackground();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              color: AppTheme.background,
            ),
          ),

          Positioned(
            top: -120,
            right: -90,
            child: _Glow(
              size: 280,
              color: AppTheme.primary.withValues(
                alpha: AppTheme.isLight ? 0.09 : 0.13,
              ),
            ),
          ),

          Positioned(
            bottom: -130,
            left: -100,
            child: _Glow(
              size: 300,
              color: AppTheme.primary.withValues(
                alpha: AppTheme.isLight ? 0.045 : 0.07,
              ),
            ),
          ),

          Positioned(
            top: MediaQuery.sizeOf(context).height * 0.42,
            left: -100,
            child: _Glow(
              size: 200,
              color: AppTheme.primary.withValues(
                alpha: AppTheme.isLight ? 0.035 : 0.045,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ================================================================
// GLOW
// ================================================================

class _Glow extends StatelessWidget {
  final double size;
  final Color color;

  _Glow({
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(
        sigmaX: 55,
        sigmaY: 55,
      ),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
        ),
      ),
    );
  }
}
