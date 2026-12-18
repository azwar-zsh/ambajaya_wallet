import 'package:material_ui/material_ui.dart';

import '../storage/prefs_service.dart';

/// State preferensi tampilan aplikasi yang tersimpan di shared_preferences.
class SettingsState extends ChangeNotifier {
  SettingsState(this._prefsService)
      : _themeMode = _themeModeFromString(_prefsService.getThemeMode()),
        _defaultCurrency = _prefsService.getDefaultCurrency();

  final PrefsService _prefsService;

  ThemeMode _themeMode;
  String _defaultCurrency;

  ThemeMode get themeMode => _themeMode;
  String get defaultCurrency => _defaultCurrency;

  /// Mengubah mode tema lalu menyimpannya ke shared_preferences.
  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await _prefsService.setThemeMode(_themeModeToString(mode));
  }

  /// Mengubah mata uang default lalu menyimpannya ke shared_preferences.
  Future<void> setDefaultCurrency(String currencyCode) async {
    final normalized = currencyCode.trim().toUpperCase();
    if (normalized.isEmpty || normalized == _defaultCurrency) return;
    _defaultCurrency = normalized;
    notifyListeners();
    await _prefsService.setDefaultCurrency(normalized);
  }

  static ThemeMode _themeModeFromString(String value) {
    switch (value) {
      case PrefsService.themeLight:
        return ThemeMode.light;
      case PrefsService.themeDark:
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String _themeModeToString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return PrefsService.themeLight;
      case ThemeMode.dark:
        return PrefsService.themeDark;
      case ThemeMode.system:
        return PrefsService.themeSystem;
    }
  }
}
