import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ambajaya_wallet/main.dart';
import 'package:ambajaya_wallet/pages/app_ui_helpers.dart';
import 'package:ambajaya_wallet/services/currency_api_service.dart';
import 'package:ambajaya_wallet/storage/prefs_service.dart';

import '../helpers/fakes.dart';

Future<PrefsService> _openSettingsPage(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await PrefsService.init();
  await tester.pumpWidget(
    AmbaJayaWalletApp(
      prefsService: prefs,
      database: FakeDatabaseHelper(monthKey: AppUiHelpers.currentMonthKey()),
      currencyApiService: CurrencyApiService(client: buildMockApiClient()),
    ),
  );
  await tester.pumpAndSettle();

  await tester.enterText(
    find.byType(TextField).at(0),
    'mahasiswa@kampus.ac.id',
  );
  await tester.enterText(find.byType(TextField).at(1), 'rahasia123');
  await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
  await tester.pumpAndSettle();

  await tester.tap(find.byTooltip('Pengaturan'));
  await tester.pumpAndSettle();
  expect(find.text('Tampilan & Preferensi'), findsOneWidget);
  return prefs;
}

void main() {
  testWidgets('SettingsPage mengubah tema dan root MaterialApp ikut berubah', (
    WidgetTester tester,
  ) async {
    final prefs = await _openSettingsPage(tester);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.system,
    );

    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    expect(prefs.getThemeMode(), PrefsService.themeDark);
  });

  testWidgets('SettingsPage menyimpan mata uang default lewat dropdown', (
    WidgetTester tester,
  ) async {
    final prefs = await _openSettingsPage(tester);
    expect(prefs.getDefaultCurrency(), 'IDR');

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('USD').last);
    await tester.pumpAndSettle();

    expect(prefs.getDefaultCurrency(), 'USD');
    expect(find.text('Mata uang default disimpan: USD'), findsOneWidget);
  });
}
