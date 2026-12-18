import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ambajaya_wallet/pages/app_ui_helpers.dart';
import 'package:ambajaya_wallet/pages/currency_page.dart';
import 'package:ambajaya_wallet/services/currency_api_service.dart';
import 'package:ambajaya_wallet/state/auth_state.dart';
import 'package:ambajaya_wallet/state/currency_state.dart';
import 'package:ambajaya_wallet/state/settings_state.dart';
import 'package:ambajaya_wallet/state/transaction_state.dart';
import 'package:ambajaya_wallet/storage/prefs_service.dart';

import '../helpers/fakes.dart';

Map<String, dynamic> _successBody() => {
  'result': 'success',
  'base_code': 'IDR',
  'time_last_update_utc': 'Fri, 18 Dec 2026 00:00:00 +0000',
  'rates': {
    'IDR': 1,
    'USD': 0.000062,
    'SGD': 0.000084,
    'EUR': 0.000058,
    'MYR': 0.00028,
    'JPY': 0.0097,
    'GBP': 0.000049,
  },
};

Widget _buildCurrencyHarness({
  required CurrencyApiService service,
  required PrefsService prefs,
}) {
  final monthKey = AppUiHelpers.currentMonthKey();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) => AuthState(initialEmail: 'mahasiswa@kampus.ac.id'),
      ),
      ChangeNotifierProvider(create: (_) => SettingsState(prefs)),
      ChangeNotifierProvider(
        create: (_) => TransactionState(
          database: FakeDatabaseHelper(monthKey: monthKey),
          initialMonthKey: monthKey,
        )..load(),
      ),
      ChangeNotifierProvider(
        create: (_) => CurrencyState(apiService: service, prefsService: prefs),
      ),
    ],
    child: MaterialApp(
      theme: AppUiHelpers.buildLightTheme(),
      home: const Scaffold(body: CurrencyPage()),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('CurrencyPage menampilkan loading lalu data kurs sukses', (
    WidgetTester tester,
  ) async {
    final prefs = await PrefsService.init();
    final completer = Completer<http.Response>();
    final service = CurrencyApiService(
      client: MockClient((_) => completer.future),
    );

    await tester.pumpWidget(
      _buildCurrencyHarness(service: service, prefs: prefs),
    );
    await tester.pump();

    expect(find.text('Memuat kurs mata uang terbaru...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    completer.complete(http.Response(jsonEncode(_successBody()), 200));
    await tester.pumpAndSettle();

    expect(find.text('Kurs terhadap IDR'), findsOneWidget);
    expect(find.text('1 USD ke IDR'), findsOneWidget);
    expect(find.text('Rp16.129'), findsOneWidget);
  });

  testWidgets('CurrencyPage menampilkan error HTTP dan bisa memuat ulang', (
    WidgetTester tester,
  ) async {
    final prefs = await PrefsService.init();
    var calls = 0;
    final service = CurrencyApiService(
      client: MockClient((_) async {
        calls++;
        if (calls == 1) {
          return http.Response('error', 500);
        }
        return http.Response(jsonEncode(_successBody()), 200);
      }),
    );

    await tester.pumpWidget(
      _buildCurrencyHarness(service: service, prefs: prefs),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gagal Memuat Kurs'), findsOneWidget);
    expect(find.text('Gagal memuat kurs (HTTP 500).'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);

    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(find.text('Kurs terhadap IDR'), findsOneWidget);
    expect(find.text('1 USD ke IDR'), findsOneWidget);
  });

  testWidgets('CurrencyPage menampilkan kondisi timeout', (
    WidgetTester tester,
  ) async {
    final prefs = await PrefsService.init();
    final service = CurrencyApiService(
      timeout: const Duration(milliseconds: 10),
      client: MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        return http.Response(jsonEncode(_successBody()), 200);
      }),
    );

    await tester.pumpWidget(
      _buildCurrencyHarness(service: service, prefs: prefs),
    );
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump();

    expect(find.text('Koneksi Melebihi Batas Waktu'), findsOneWidget);
    expect(
      find.text('Permintaan kurs melebihi batas waktu. Coba lagi.'),
      findsOneWidget,
    );

    // Selesaikan timer MockClient agar tidak ada timer tertunda saat test selesai.
    await tester.pump(const Duration(milliseconds: 120));
  });

  testWidgets('CurrencyPage menampilkan kondisi data kurs kosong', (
    WidgetTester tester,
  ) async {
    final prefs = await PrefsService.init();
    final service = CurrencyApiService(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'result': 'success',
            'base_code': 'IDR',
            'time_last_update_utc': 'Fri, 18 Dec 2026 00:00:00 +0000',
            'rates': {'IDR': 1, 'XYZ': 2},
          }),
          200,
        ),
      ),
    );

    await tester.pumpWidget(
      _buildCurrencyHarness(service: service, prefs: prefs),
    );
    await tester.pumpAndSettle();

    expect(find.text('Data Kurs Kosong'), findsOneWidget);
    expect(
      find.text('Tidak ada kurs yang tersedia untuk mata uang yang dipilih.'),
      findsOneWidget,
    );
  });
}
