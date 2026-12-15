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
  bool _themesExpanded = false;
  bool _hapticsEnabled = AppPreferences.hapticsEnabled;
  bool _liveActivitiesEnabled = AppPreferences.liveActivitiesEnabled;
  bool _savingLiveActivities = false;
  String _themeLabel(String key) {
    return AppStrings.t('theme_$key');
  }
  String _version = 'BearCord';
  String _theme = AppPreferences.theme;
  String _language = AppPreferences.language;
  static const _themes = <(String, String, Color, Color)>[
    ('dark', 'Dark', Color(0xFFFFD000), Color(0xFF090909)),
    ('light', 'Light', Color(0xFFF5B301), Color(0xFFF5F5F5)),
    ('contrast', 'Contrast', Color(0xFFFFEE00), Color(0xFF000000)),
    ('midnight', 'Midnight', Color(0xFF6EA8FF), Color(0xFF080D1A)),
    ('forest', 'Forest', Color(0xFF4ADE80), Color(0xFF07150D)),
    ('rose', 'Rose', Color(0xFFF472B6), Color(0xFF1A0B13)),
    ('mars', 'Mars', Color(0xFFC1442E), Color(0xFF1A0C09)),
    ('lava', 'Lava', Color(0xFFF97316), Color(0xFF1C0B04)),
    ('neon', 'Neon', Color(0xFFA3E635), Color(0xFF101806)),
    ('violet', 'Violet', Color(0xFFA855F7), Color(0xFF11091D)),
    ('mint', 'Mint', Color(0xFF2DD4BF), Color(0xFF071714)),
    ('ocean', 'Ocean', Color(0xFF38BDF8), Color(0xFF07131C)),
    ('dune', 'Dune', Color(0xFFF59E0B), Color(0xFF1A1207)),
    ('coffee', 'Coffee', Color(0xFFD97706), Color(0xFF17100A)),
    ('amour', 'Amour', Color(0xFFDC2626), Color(0xFF1A080B)),
    ('space', 'Space', Color(0xFF818CF8), Color(0xFF0B0B1C)),
    ('sunset', 'Sunset', Color(0xFFFB923C), Color(0xFF1C0D08)),
    ('steel', 'Steel', Color(0xFF94A3B8), Color(0xFF101418)),
    ('apple', 'Apple', Color(0xFF23A55A), Color(0xFFF1F8F3)),
    ('melissa', 'Melissa', Color(0xFF14B8A6), Color(0xFFEAF8F5)),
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
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _themesExpanded ? _themes.length : 6,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.42,
                    ),
                    itemBuilder: (context, index) {
                      final item = _themes[index];
                      final selected = _theme == item.$1;

                      return _ThemePreviewCard(
                        name: _themeLabel(item.$1),
                        accent: item.$3,
                        cardBackground: item.$4,
                        selected: selected,
                        onTap: () async {
                          AppHaptics.selection();
                          await AppPreferences.setTheme(item.$1);
                          AppTheme.themeNotifier.value = item.$1;

                          if (mounted) {
                            setState(() => _theme = item.$1);
                          }
                        },
                      );
                    },
                  ),

                  const SizedBox(height: 8),

                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: () {
                        AppHaptics.selection();
                        setState(() {
                          _themesExpanded = !_themesExpanded;
                        });
                      },
                      icon: AnimatedRotation(
                        turns: _themesExpanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: const Icon(Icons.keyboard_arrow_down_rounded),
                      ),
                      label: Text(
                        AppStrings.t(
                          _themesExpanded
                              ? 'show_less_themes'
                              : 'show_all_themes',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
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


class _ThemePreviewCard extends StatelessWidget {
  final String name;
  final Color accent;
  final Color cardBackground;
  final bool selected;
  final VoidCallback onTap;

  const _ThemePreviewCard({
    required this.name,
    required this.accent,
    required this.cardBackground,
    required this.selected,
    required this.onTap,
  });


  @override
  Widget build(BuildContext context) {
    final isLight = cardBackground.computeLuminance() > 0.5;

    final surface = isLight
        ? const Color(0xFFFFFFFF)
        : Color.lerp(cardBackground, Colors.white, 0.09)!;

    final background = cardBackground;

    final muted = isLight
        ? const Color(0xFF777777)
        : const Color(0xFFAAAAAA);

    final textColor = isLight
        ? const Color(0xFF171717)
        : const Color(0xFFF5F5F5);

    final sidebarColor = isLight
        ? const Color(0xFFEAEAEA)
        : Color.lerp(cardBackground, Colors.white, 0.045)!;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: cardBackground,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: selected ? accent : AppTheme.glassBorder,
          width: selected ? 2 : 1,
        ),
        boxShadow: selected
            ? [
          BoxShadow(
            color: accent.withValues(alpha: 0.17),
            blurRadius: 13,
            spreadRadius: 1,
          ),
        ]
            : [],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.65),
                        width: 1.2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Container(
                              color: sidebarColor,
                              padding: const EdgeInsets.all(5),
                              child: Column(
                                crossAxisAlignment:
                                CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 23,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: accent,
                                      borderRadius:
                                      BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  ...List.generate(
                                    3,
                                        (index) =>
                                        Container(
                                          margin: const EdgeInsets.only(
                                            bottom: 4,
                                          ),
                                          height: 4,
                                          width: index == 1 ? 17 : 25,
                                          decoration: BoxDecoration(
                                            color: muted.withValues(
                                              alpha: 0.6,
                                            ),
                                            borderRadius:
                                            BorderRadius.circular(4),
                                          ),
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 4,
                            child: Container(
                              color: background,
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                crossAxisAlignment:
                                CrossAxisAlignment.stretch,
                                children: [
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      width: 42,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: surface,
                                        border: Border.all(
                                          color: accent.withValues(
                                            alpha: 0.22,
                                          ),
                                          width: 0.8,
                                        ),
                                        borderRadius:
                                        BorderRadius.circular(5),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: Container(
                                      width: 36,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: accent,
                                        border: Border.all(
                                          color: accent.withValues(
                                            alpha: 0.55,
                                          ),
                                          width: 0.8,
                                        ),
                                        borderRadius:
                                        BorderRadius.circular(5),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ),
                    if (selected)
                      Icon(
                        Icons.check_circle_rounded,
                        size: 17,
                        color: accent,
                      )
                    else
                      Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}