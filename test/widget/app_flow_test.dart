import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ambajaya_wallet/main.dart';
import 'package:ambajaya_wallet/pages/app_ui_helpers.dart';
import 'package:ambajaya_wallet/services/currency_api_service.dart';
import 'package:ambajaya_wallet/storage/prefs_service.dart';

import '../helpers/fakes.dart';

void main() {
  testWidgets(
    'Root Provider menjalankan login, ringkasan, kurs GET, dan POST laporan',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefsService = await PrefsService.init();
      final fakeDb = FakeDatabaseHelper(
        monthKey: AppUiHelpers.currentMonthKey(),
      );
      final requests = <http.Request>[];
      final client = buildMockApiClient(requests: requests);

      await tester.pumpWidget(
        AmbaJayaWalletApp(
          prefsService: prefsService,
          database: fakeDb,
          currencyApiService: CurrencyApiService(client: client),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akun'), findsOneWidget);

      await tester.enterText(
        find.byType(TextField).at(0),
        'mahasiswa@kampus.ac.id',
      );
      await tester.enterText(find.byType(TextField).at(1), 'rahasia123');
      await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Saldo Bulan Ini'), findsOneWidget);
      expect(find.text('Rp1.000.000'), findsOneWidget);
      expect(
        find.text('2 data menunggu sinkronisasi (offline)'),
        findsOneWidget,
      );

      await tester.tap(find.text('Kurs'));
      await tester.pumpAndSettle();

      expect(find.text('Kurs terhadap IDR'), findsOneWidget);
      expect(find.text('1 USD ke IDR'), findsOneWidget);
      expect(
        requests.any(
          (request) =>
              request.method == 'GET' &&
              request.url.toString().contains('open.er-api.com'),
        ),
        isTrue,
      );

      await tester.ensureVisible(find.text('Kirim Laporan Bulanan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kirim Laporan Bulanan'));
      await tester.pumpAndSettle();

      expect(requests.any((request) => request.method == 'POST'), isTrue);
      expect(find.textContaining('ID respons: 101'), findsWidgets);
    },
  );
}
