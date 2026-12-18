import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ambajaya_wallet/main.dart';
import 'package:ambajaya_wallet/models/budget_model.dart';
import 'package:ambajaya_wallet/models/category_model.dart';
import 'package:ambajaya_wallet/models/transaction_model.dart';
import 'package:ambajaya_wallet/pages/login_page.dart';
import 'package:ambajaya_wallet/services/currency_api_service.dart';
import 'package:ambajaya_wallet/state/auth_state.dart';
import 'package:ambajaya_wallet/storage/database_helper.dart';
import 'package:ambajaya_wallet/storage/prefs_service.dart';

void main() {
  testWidgets('LoginPage memperbarui AuthState setelah login valid', (
    WidgetTester tester,
  ) async {
    final authState = AuthState();

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthState>.value(
        value: authState,
        child: const MaterialApp(home: LoginPage()),
      ),
    );

    expect(find.text('Masuk ke Akun'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField).at(0),
      'mahasiswa@kampus.ac.id',
    );
    await tester.enterText(find.byType(TextField).at(1), 'rahasia123');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pump();

    expect(authState.isAuthenticated, isTrue);
    expect(authState.userEmail, 'mahasiswa@kampus.ac.id');
  });

  testWidgets('Root Provider menampilkan ringkasan dan kurs dari API', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefsService = await PrefsService.init();
    final fakeDb = _FakeDatabaseHelper();
    final requests = <http.Request>[];

    final client = MockClient((request) async {
      requests.add(request);
      if (request.method == 'GET') {
        return http.Response(
          jsonEncode({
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
          }),
          200,
        );
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(jsonEncode({'id': 101, ...body}), 201);
    });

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

    await tester.tap(find.text('Kurs'));
    await tester.pumpAndSettle();

    expect(find.text('Kurs terhadap IDR'), findsOneWidget);
    expect(find.text('1 USD ke IDR'), findsOneWidget);

    await tester.ensureVisible(find.text('Kirim Laporan Bulanan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kirim Laporan Bulanan'));
    await tester.pumpAndSettle();

    expect(
      requests.any((request) => request.method == 'POST'),
      isTrue,
    );
    expect(find.textContaining('ID respons: 101'), findsWidgets);
  });
}

/// Database palsu di memori untuk menguji alur Provider tanpa plugin SQLite.
class _FakeDatabaseHelper extends DatabaseHelper {
  _FakeDatabaseHelper() : super(dbName: 'fake_test.db');

  static final DateTime _now = DateTime(2026, 12, 18, 10, 0);

  @override
  Future<List<CategoryModel>> getCategories({String? type}) async {
    const categories = [
      CategoryModel(
        id: 'cat-makan',
        name: 'Makan & Minum',
        type: CategoryModel.typeExpense,
        iconKey: 'food',
        colorValue: 0xFFE53935,
      ),
      CategoryModel(
        id: 'cat-uang-saku',
        name: 'Uang Saku',
        type: CategoryModel.typeIncome,
        iconKey: 'allowance',
        colorValue: 0xFF43A047,
      ),
    ];
    if (type == null || type.isEmpty) return categories;
    return categories.where((category) => category.type == type).toList();
  }

  @override
  Future<List<TransactionModel>> getTransactions({
    String? month,
    String? type,
    String? categoryId,
  }) async {
    final transactions = [
      TransactionModel(
        id: 'tx-1',
        amount: 1500000,
        categoryId: 'cat-uang-saku',
        type: TransactionModel.typeIncome,
        date: DateTime(2026, 12, 1),
        note: 'Uang saku bulanan',
        updatedAt: _now,
      ),
      TransactionModel(
        id: 'tx-2',
        amount: 500000,
        categoryId: 'cat-makan',
        type: TransactionModel.typeExpense,
        date: DateTime(2026, 12, 18),
        note: 'Makan siang',
        updatedAt: _now,
      ),
    ];
    return transactions.where((transaction) {
      if (type != null && transaction.type != type) return false;
      if (categoryId != null && transaction.categoryId != categoryId) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<Map<String, double>> getMonthlyTotals(String month) async {
    return {'income': 1500000, 'expense': 500000, 'balance': 1000000};
  }

  @override
  Future<Map<String, double>> getExpenseByCategory(String month) async {
    return {'cat-makan': 500000};
  }

  @override
  Future<List<BudgetModel>> getBudgetsByMonth(String month) async {
    return [
      BudgetModel(
        id: 'budget-1',
        categoryId: 'cat-makan',
        month: month,
        limitAmount: 750000,
        updatedAt: _now,
      ),
    ];
  }

  @override
  Future<int> countPendingSyncItems() async => 2;
}
