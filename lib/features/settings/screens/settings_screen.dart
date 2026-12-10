import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../config/app_theme.dart';
import '../../../config/app_localizations.dart';
import '../../../core/services/app_haptics.dart';
import '../../../core/services/app_preferences.dart';
import '../../../core/services/live_activity_service.dart';
import '../../../core/services/notification_service.dart';
import 'blocked_users_screen.dart';
import 'bots_screen.dart';

class SettingsScreen extends StatefulWidget {
  SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _hapticsEnabled = AppPreferences.hapticsEnabled;
  bool _liveActivitiesEnabled = AppPreferences.liveActivitiesEnabled;
  bool _savingLiveActivities = false;
  String _version = 'BearCord';
  String _theme = AppPreferences.theme;
  String _language = AppPreferences.language;
  static const _themes = <(String, String, Color)>[
    ('dark', 'Dark', Color(0xFFFFD000)), ('light', 'Light', Color(0xFFF5B301)), ('contrast', 'Contrast', Color(0xFFFFEE00)),
    ('midnight', 'Midnight', Color(0xFF6EA8FF)), ('forest', 'Forest', Color(0xFF4ADE80)), ('rose', 'Rose', Color(0xFFF472B6)),
    ('mars', 'Mars', Color(0xFFC1442E)), ('lava', 'Lava', Color(0xFFF97316)), ('neon', 'Neon', Color(0xFFA3E635)),
    ('violet', 'Violet', Color(0xFFA855F7)), ('mint', 'Mint', Color(0xFF2DD4BF)), ('ocean', 'Ocean', Color(0xFF38BDF8)),
    ('dune', 'Dune', Color(0xFFF59E0B)), ('coffee', 'Coffee', Color(0xFFD97706)), ('amour', 'Amour', Color(0xFFDC2626)),
    ('space', 'Space', Color(0xFF818CF8)), ('sunset', 'Sunset', Color(0xFFFB923C)), ('steel', 'Steel', Color(0xFF94A3B8)),
    ('apple', 'Apple', Color(0xFF23A55A)), ('melissa', 'Melissa', Color(0xFF14B8A6)),
  ];

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _version = '${info.version} (${info.buildNumber})');
    } catch (_) {
      // Keep the app name as a fallback.
    }
  }

  Future<void> _setHaptics(bool value) async {
    AppHaptics.selection();
    try {
      await AppPreferences.setHapticsEnabled(value);
      if (!mounted) return;
      setState(() => _hapticsEnabled = value);
      if (value) AppHaptics.selection();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить настройку')),
      );
    }
  }

  Future<void> _setLiveActivities(bool value) async {
    if (_savingLiveActivities) return;
    AppHaptics.selection();

    setState(() {
      _liveActivitiesEnabled = value;
      _savingLiveActivities = true;
    });

    try {
      await AppPreferences.setLiveActivitiesEnabled(value);

      if (!value && Platform.isIOS) {
        await LiveActivityService.stop();
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              value
                  ? 'Live Activities включены'
                  : 'Все Live Activities остановлены',
            ),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      setState(() => _liveActivitiesEnabled = !value);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить настройку')),
      );
    } finally {
      if (mounted) setState(() => _savingLiveActivities = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(AppStrings.t('settings')),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          _SettingsSectionTitle(AppStrings.t('appearance')),
          _SettingsCard(children: [
            ListTile(
              leading: _SettingsIcon(Icons.language_rounded),
              title: Text(AppStrings.t('language')),
              subtitle: Text(AppStrings.t('language_note')),
              trailing: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _language,
                  items: const [
                    DropdownMenuItem(value: 'ru', child: Text('Русский')),
                    DropdownMenuItem(value: 'en', child: Text('English')),
                    DropdownMenuItem(value: 'es', child: Text('Español')),
                  ],
                  onChanged: (value) async {
                    if (value == null) return;
                    await AppPreferences.setLanguage(value);
                    AppStrings.languageNotifier.value = value;
                    if (mounted) setState(() => _language = value);
                  },
                ),
              ),
            ),
            Divider(height: 1),
            Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 12), child: Wrap(spacing: 9, runSpacing: 9, children: [
              for (final item in _themes)
                ChoiceChip(
                  label: Text(item.$2),
                  avatar: CircleAvatar(radius: 6, backgroundColor: item.$3),
                  selected: _theme == item.$1,
                  onSelected: (_) async {
                    AppHaptics.selection();
                    await AppPreferences.setTheme(item.$1);
                    AppTheme.themeNotifier.value = item.$1;
                    if (mounted) setState(() => _theme = item.$1);
                  },
                ),
            ])),
            Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 14), child: Text('20 тем из BearCord Web. Выбор сохраняется на устройстве.', style: TextStyle(color: AppTheme.textMuted, fontSize: 12))),
          ]),
          SizedBox(height: 24),
          _SettingsSectionTitle(AppStrings.t('interaction')),
          _SettingsCard(
            children: [
              SwitchListTile.adaptive(
                value: _hapticsEnabled,
                onChanged: _setHaptics,
                activeColor: AppTheme.primary,
                secondary: _SettingsIcon(Icons.vibration_rounded),
                title: Text(AppStrings.t('haptics')),
                subtitle: Text(
                  'Лёгкая вибрация при нажатиях и действиях',
                ),
              ),
            ],
          ),
          if (Platform.isIOS) ...[
            SizedBox(height: 24),
            _SettingsSectionTitle('iOS'),
            _SettingsCard(
              children: [
                SwitchListTile.adaptive(
                  value: _liveActivitiesEnabled,
                  onChanged: _savingLiveActivities ? null : _setLiveActivities,
                  activeColor: AppTheme.primary,
                  secondary: _SettingsIcon(Icons.lock_clock_rounded),
                  title: Text('Live Activities'),
                  subtitle: Text(
                    'Показывать активность BearCord на экране блокировки и Dynamic Island',
                  ),
                ),
                if (_savingLiveActivities)
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
              ],
            ),
            Padding(
              padding: EdgeInsets.only(left: 4, top: 9),
              child: Text(
                'При отключении BearCord остановит все свои активные Live Activities. Системная настройка iOS при этом не меняется.',
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
            ),
          ],
          SizedBox(height: 24),
          _SettingsSectionTitle(AppStrings.t('notifications')),
          _SettingsCard(
            children: [
              ListTile(
                leading: _SettingsIcon(Icons.notifications_active_rounded),
                title: Text(AppStrings.t('push')),
                subtitle: Text(NotificationService.instance.isConfigured ? 'Firebase подключён · FCM активен' : 'Ожидают конфигурацию Firebase'),
                trailing: Icon(NotificationService.instance.isConfigured ? Icons.check_circle_rounded : Icons.pending_outlined, color: NotificationService.instance.isConfigured ? AppTheme.success : AppTheme.primary),
                onTap: () async {
                  AppHaptics.selection();
                  if (!NotificationService.instance.isConfigured) {
                    showDialog<void>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: Text(AppStrings.t('firebase_setup')),
                        content: SingleChildScrollView(child: Text(
                          '1. Создай проект Firebase.\n\n'
                          '2. Добавь Android-приложение tailsbear.ru.bearcord и помести google-services.json в android/app/.\n\n'
                          '3. Добавь iOS Bundle ID из Runner, подключи GoogleService-Info.plist, Push Notifications и APNs key.\n\n'
                          '4. Включи Google Services Gradle plugin по FIREBASE_SETUP_RU.md и пересобери приложение.\n\n'
                          '5. На сервере примени миграцию push_devices, обнови Backend/api/v2.php и задай BEARCORD_FIREBASE_SERVICE_ACCOUNT для PHP-FPM.\n\n'
                          'Service account JSON и APNs .p8 не добавляй в приложение или публичный каталог. Полная инструкция находится в FIREBASE_SETUP_RU.md.',
                        )),
                        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(AppStrings.t('got_it')))],
                      ),
                    );
                    return;
                  }
                  try {
                    await NotificationService.instance.requestPermission();
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Запрос разрешения на уведомления отправлен')));
                  } catch (error) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось запросить разрешение: $error')));
                  }
                },
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.only(left: 4, top: 9),
            child: Text(
              'После добавления Firebase-конфигов приложение само инициализирует FCM и регистрирует токен на сервере. Для исходящей доставки также нужна серверная service account-настройка из FIREBASE_SETUP_RU.md.',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 12, height: 1.45),
            ),
          ),
          SizedBox(height: 24),
          _SettingsSectionTitle('Аккаунт'),
          _SettingsCard(
            children: [
              ListTile(
                leading: _SettingsIcon(Icons.smart_toy_rounded),
                title: Text(AppStrings.t('my_bots')),
                subtitle: Text(AppStrings.t('bot_management_note')),
                trailing: Icon(Icons.chevron_right_rounded),
                onTap: () {
                  AppHaptics.selection();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => BotsScreen()),
                  );
                },
              ),
              Divider(height: 1, indent: 68),
              ListTile(
                leading: _SettingsIcon(Icons.block_rounded),
                title: Text(AppStrings.t('blocked')),
                subtitle: Text(AppStrings.t('blocked_note')),
                trailing: Icon(Icons.chevron_right_rounded),
                onTap: () {
                  AppHaptics.selection();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => BlockedUsersScreen()),
                  );
                },
              ),
            ],
          ),
          SizedBox(height: 28),
          _SettingsSectionTitle('О приложении'),
          _SettingsCard(
            children: [
              ListTile(
                leading: _SettingsIcon(Icons.pets_rounded),
                title: Text('BearCord'),
                subtitle: Text('Версия $_version'),
                trailing: Icon(
                  Icons.check_circle_rounded,
                  color: AppTheme.online,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SettingsSectionTitle extends StatelessWidget {
  final String title;

  _SettingsSectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .65),
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;

  _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.glassBorder),
      ),
      child: Column(children: children),
    );
  }
}

class _SettingsIcon extends StatelessWidget {
  final IconData icon;

  _SettingsIcon(this.icon);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: Theme.of(context).colorScheme.primary, size: 20),
    );
  }
}
