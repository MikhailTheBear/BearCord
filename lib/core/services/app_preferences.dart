import 'package:shared_preferences/shared_preferences.dart';

/// Preferences shared by the app UI and native integrations.
/// Values are cached in memory so haptic feedback never waits for disk I/O.
class AppPreferences {
  AppPreferences._();

  static const String _hapticsKey = 'bearcord_haptics_enabled';
  static const String _liveActivitiesKey = 'bearcord_live_activities_enabled';
  static const String _themeKey = 'bearcord_theme';
  static const String _languageKey = 'bearcord_language';

  static bool _initialized = false;
  static bool _hapticsEnabled = true;
  static bool _liveActivitiesEnabled = true;
  static String _theme = 'dark';
  static String _language = 'ru';

  static bool get hapticsEnabled => _hapticsEnabled;
  static bool get liveActivitiesEnabled => _liveActivitiesEnabled;
  static String get theme => _theme;
  static String get language => _language;

  static Future<void> initialize() async {
    if (_initialized) return;

    try {
      final preferences = await SharedPreferences.getInstance();
      _hapticsEnabled = preferences.getBool(_hapticsKey) ?? true;
      _liveActivitiesEnabled = preferences.getBool(_liveActivitiesKey) ?? true;
      _theme = preferences.getString(_themeKey) ?? 'dark';
      _language = preferences.getString(_languageKey) ?? 'ru';
    } catch (_) {
      // Keep safe defaults if preferences are temporarily unavailable.
    }

    _initialized = true;
  }

  static Future<void> setHapticsEnabled(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_hapticsKey, enabled);
    _hapticsEnabled = enabled;
  }

  static Future<void> setLanguage(String language) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_languageKey, language);
    _language = language;
  }

  static Future<void> setTheme(String theme) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_themeKey, theme);
    _theme = theme;
  }

  static Future<void> setLiveActivitiesEnabled(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_liveActivitiesKey, enabled);
    _liveActivitiesEnabled = enabled;
  }
}
