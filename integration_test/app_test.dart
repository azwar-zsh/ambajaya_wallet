import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ambajaya_wallet/main.dart';
import 'package:ambajaya_wallet/models/budget_model.dart';
import 'package:ambajaya_wallet/models/transaction_model.dart';
import 'package:ambajaya_wallet/pages/app_ui_helpers.dart';
import 'package:ambajaya_wallet/services/currency_api_service.dart';
import 'package:ambajaya_wallet/storage/database_helper.dart';
import 'package:ambajaya_wallet/storage/prefs_service.dart';

import '../test/helpers/fakes.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Alur utama login, ringkasan, transaksi, anggaran, kurs, dan POST laporan',
    (WidgetTester tester) async {
      final monthKey = AppUiHelpers.currentMonthKey();
      final now = DateTime.now();
      final requests = <http.Request>[];

      final prefs = await PrefsService.init();
      await prefs.clearAll();

      final db = DatabaseHelper(
        dbName: 'integration_${now.microsecondsSinceEpoch}.db',
      );
      addTearDown(db.close);

      await db.upsertTransaction(
        TransactionModel(
          id: 'integration-income',
          amount: 1500000,
          categoryId: 'cat-uang-saku',
          type: TransactionModel.typeIncome,
          date: DateTime(now.year, now.month, 1),
          note: 'Uang saku bulanan',
          updatedAt: now,
        ),
      );
      await db.upsertTransaction(
        TransactionModel(
          id: 'integration-expense',
          amount: 500000,
          categoryId: 'cat-makan',
          type: TransactionModel.typeExpense,
          date: DateTime(now.year, now.month, 18),
          note: 'Makan siang',
          updatedAt: now,
        ),
      );
      await db.saveBudget(
        BudgetModel(
          id: 'integration-budget',
          categoryId: 'cat-makan',
          month: monthKey,
          limitAmount: 750000,
          updatedAt: now,
        ),
      );

      await tester.pumpWidget(
        AmbaJayaWalletApp(
          prefsService: prefs,
          database: db,
          currencyApiService: CurrencyApiService(
            client: buildMockApiClient(requests: requests),
          ),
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

      Future<void> tapNav(String label) async {
        await tester.tap(
          find.descendant(
            of: find.byType(BottomNavigationBar),
            matching: find.text(label),
          ),
        );
        await tester.pumpAndSettle();
      }

      await tapNav('Transaksi');
      expect(find.text('Daftar Transaksi'), findsOneWidget);
      expect(find.text('Uang Saku'), findsOneWidget);
      expect(find.text('Makan & Minum'), findsOneWidget);

      await tapNav('Anggaran');
      expect(find.text('Anggaran Bulanan'), findsOneWidget);
      expect(find.text('Total Anggaran Terpasang'), findsOneWidget);
      expect(find.text('Aman'), findsOneWidget);

      await tapNav('Kurs');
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

      await tester.scrollUntilVisible(
        find.text('Kirim Laporan Bulanan'),
        300,
        scrollable: find.byType(Scrollable),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kirim Laporan Bulanan'));
      await tester.pumpAndSettle();

      expect(requests.any((request) => request.method == 'POST'), isTrue);
      expect(find.textContaining('ID respons: 101'), findsWidgets);
    },
  );
}
