import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ambajaya_wallet/storage/prefs_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('PrefsService memakai nilai default saat preferensi kosong', () async {
    final prefs = await PrefsService.init();

    expect(prefs.getThemeMode(), PrefsService.themeSystem);
    expect(prefs.getDefaultCurrency(), 'IDR');
    expect(prefs.getCachedRatesJson(), isNull);
    expect(prefs.getCachedRatesUpdatedAt(), isNull);
  });

  test(
    'setThemeMode menormalkan nilai dan menolak mode tidak dikenal',
    () async {
      final prefs = await PrefsService.init();

      await prefs.setThemeMode(' DARK ');
      expect(prefs.getThemeMode(), PrefsService.themeDark);

      expect(() => prefs.setThemeMode('ungu'), throwsArgumentError);
    },
  );

  test('setDefaultCurrency menormalkan kode dan menolak kode kosong', () async {
    final prefs = await PrefsService.init();

    await prefs.setDefaultCurrency(' usd ');
    expect(prefs.getDefaultCurrency(), 'USD');

    expect(() => prefs.setDefaultCurrency('   '), throwsArgumentError);
  });

  test('cache kurs dapat disimpan, dibaca, dan dibersihkan', () async {
    final prefs = await PrefsService.init();
    await prefs.saveCachedRates('{"base_code":"IDR"}', '18 Des 2026');

    expect(prefs.getCachedRatesJson(), '{"base_code":"IDR"}');
    expect(prefs.getCachedRatesUpdatedAt(), '18 Des 2026');

    await prefs.clearCachedRates();
    expect(prefs.getCachedRatesJson(), isNull);
    expect(prefs.getCachedRatesUpdatedAt(), isNull);
  });
}
