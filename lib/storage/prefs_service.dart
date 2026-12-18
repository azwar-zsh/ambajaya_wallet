import 'package:shared_preferences/shared_preferences.dart';

/// Layanan penyimpanan preferensi ringan menggunakan shared_preferences.
///
/// Menyimpan minimal dua preferensi utama (tema dan mata uang default),
/// ditambah cadangan string JSON kurs terakhir untuk kondisi offline.
class PrefsService {
  PrefsService(this._prefs);

  static const String keyThemeMode = 'theme_mode';
  static const String keyDefaultCurrency = 'default_currency';
  static const String keyCachedRatesJson = 'cached_rates_json';
  static const String keyCachedRatesUpdatedAt = 'cached_rates_updated_at';

  static const String themeSystem = 'system';
  static const String themeLight = 'light';
  static const String themeDark = 'dark';

  static const Set<String> allowedThemeModes = {
    themeSystem,
    themeLight,
    themeDark,
  };

  final SharedPreferences _prefs;

  /// Membuat instance PrefsService dari SharedPreferences perangkat.
  static Future<PrefsService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return PrefsService(prefs);
  }

  /// Mengambil mode tema tersimpan: 'system', 'light', atau 'dark'.
  String getThemeMode() {
    final value = _prefs.getString(keyThemeMode);
    if (value != null && allowedThemeModes.contains(value)) {
      return value;
    }
    return themeSystem;
  }

  /// Menyimpan mode tema ('system', 'light', atau 'dark').
  Future<bool> setThemeMode(String mode) {
    final normalized = mode.trim().toLowerCase();
    if (!allowedThemeModes.contains(normalized)) {
      throw ArgumentError.value(
        mode,
        'mode',
        'Nilai tema harus salah satu dari: system, light, dark.',
      );
    }
    return _prefs.setString(keyThemeMode, normalized);
  }

  /// Mengambil kode mata uang default (default: 'IDR').
  String getDefaultCurrency() {
    final value = _prefs.getString(keyDefaultCurrency);
    if (value == null || value.trim().isEmpty) {
      return 'IDR';
    }
    return value.trim().toUpperCase();
  }

  /// Menyimpan kode mata uang default (misalnya 'IDR' atau 'USD').
  Future<bool> setDefaultCurrency(String currencyCode) {
    final normalized = currencyCode.trim().toUpperCase();
    if (normalized.isEmpty) {
      throw ArgumentError.value(
        currencyCode,
        'currencyCode',
        'Kode mata uang tidak boleh kosong.',
      );
    }
    return _prefs.setString(keyDefaultCurrency, normalized);
  }

  /// Cadangan opsional respons JSON kurs terakhir untuk Azwar (saat API offline).
  String? getCachedRatesJson() => _prefs.getString(keyCachedRatesJson);

  String? getCachedRatesUpdatedAt() =>
      _prefs.getString(keyCachedRatesUpdatedAt);

  Future<void> saveCachedRates(String rawJson, String updatedAt) async {
    await _prefs.setString(keyCachedRatesJson, rawJson);
    await _prefs.setString(keyCachedRatesUpdatedAt, updatedAt);
  }

  Future<void> clearCachedRates() async {
    await _prefs.remove(keyCachedRatesJson);
    await _prefs.remove(keyCachedRatesUpdatedAt);
  }

  Future<bool> clearAll() => _prefs.clear();
}