import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ambajaya_wallet/state/auth_state.dart';
import 'package:ambajaya_wallet/state/settings_state.dart';
import 'package:ambajaya_wallet/storage/prefs_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AuthState', () {
    test('signIn menormalkan email dan memberi notifikasi satu kali', () {
      final state = AuthState();
      var notifications = 0;
      state.addListener(() => notifications++);

      expect(state.isAuthenticated, isFalse);
      state.signIn('  mahasiswa@kampus.ac.id  ');

      expect(state.isAuthenticated, isTrue);
      expect(state.userEmail, 'mahasiswa@kampus.ac.id');
      expect(notifications, 1);

      state.signIn('mahasiswa@kampus.ac.id');
      state.signIn('   ');
      expect(notifications, 1);
    });

    test(
      'signOut menutup sesi dan tidak memberi notifikasi saat tidak aktif',
      () {
        final state = AuthState(initialEmail: 'mahasiswa@kampus.ac.id');
        var notifications = 0;
        state.addListener(() => notifications++);

        state.signOut();
        expect(state.isAuthenticated, isFalse);
        expect(state.userEmail, isNull);
        expect(notifications, 1);

        state.signOut();
        expect(notifications, 1);
      },
    );
  });

  group('SettingsState', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({
        PrefsService.keyThemeMode: PrefsService.themeDark,
        PrefsService.keyDefaultCurrency: 'usd',
      });
    });

    test('membaca preferensi awal dari shared_preferences', () async {
      final prefs = await PrefsService.init();
      final state = SettingsState(prefs);

      expect(state.themeMode, ThemeMode.dark);
      expect(state.defaultCurrency, 'USD');
    });

    test('mengubah tema dan mata uang lalu menyimpannya ke prefs', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await PrefsService.init();
      final state = SettingsState(prefs);
      var notifications = 0;
      state.addListener(() => notifications++);

      await state.setThemeMode(ThemeMode.light);
      await state.setDefaultCurrency(' sgd ');

      expect(state.themeMode, ThemeMode.light);
      expect(state.defaultCurrency, 'SGD');
      expect(prefs.getThemeMode(), PrefsService.themeLight);
      expect(prefs.getDefaultCurrency(), 'SGD');
      expect(notifications, 2);
    });

    test(
      'nilai kosong atau sama tidak mengubah state dan tidak menyimpan',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await PrefsService.init();
        final state = SettingsState(prefs);
        var notifications = 0;
        state.addListener(() => notifications++);

        await state.setThemeMode(ThemeMode.system);
        await state.setThemeMode(ThemeMode.light);
        await state.setThemeMode(ThemeMode.light);
        await state.setDefaultCurrency('IDR');
        await state.setDefaultCurrency('   ');

        expect(state.themeMode, ThemeMode.light);
        expect(state.defaultCurrency, 'IDR');
        expect(prefs.getThemeMode(), PrefsService.themeLight);
        expect(notifications, 1);
      },
    );
  });
}
