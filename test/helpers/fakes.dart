import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ambajaya_wallet/models/budget_model.dart';
import 'package:ambajaya_wallet/models/category_model.dart';
import 'package:ambajaya_wallet/models/transaction_model.dart';
import 'package:ambajaya_wallet/storage/database_helper.dart';

const String testMonthKey = '2026-12';

/// Database palsu di memori untuk pengujian tanpa plugin SQLite.
class FakeDatabaseHelper extends DatabaseHelper {
  FakeDatabaseHelper({
    String monthKey = testMonthKey,
    List<CategoryModel>? categories,
    List<TransactionModel>? transactions,
    List<BudgetModel>? budgets,
    this.pendingCount = 2,
    this.failReads = false,
  }) : _categories = List.of(categories ?? _defaultCategories()),
       _transactions = List.of(transactions ?? _defaultTransactions(monthKey)),
       _budgets = List.of(budgets ?? _defaultBudgets(monthKey)),
       super(dbName: 'fake_test.db');

  final List<CategoryModel> _categories;
  final List<TransactionModel> _transactions;
  final List<BudgetModel> _budgets;

  int pendingCount;
  bool failReads;
  int _sequence = 0;

  static final DateTime _updatedAt = DateTime(2026, 12, 18, 10);

  static List<CategoryModel> _defaultCategories() => const [
    CategoryModel(
      id: 'cat-makan',
      name: 'Makan & Minum',
      type: CategoryModel.typeExpense,
      iconKey: 'food',
      colorValue: 0xFFE53935,
    ),
    CategoryModel(
      id: 'cat-transport',
      name: 'Transportasi',
      type: CategoryModel.typeExpense,
      iconKey: 'transport',
      colorValue: 0xFF1E88E5,
    ),
    CategoryModel(
      id: 'cat-uang-saku',
      name: 'Uang Saku',
      type: CategoryModel.typeIncome,
      iconKey: 'allowance',
      colorValue: 0xFF43A047,
    ),
  ];

  static List<TransactionModel> _defaultTransactions(String monthKey) {
    final parts = monthKey.split('-');
    final year = int.tryParse(parts[0]) ?? 2026;
    final month = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 12;
    return [
      TransactionModel(
        id: 'tx-1',
        amount: 1500000,
        categoryId: 'cat-uang-saku',
        type: TransactionModel.typeIncome,
        date: DateTime(year, month, 1),
        note: 'Uang saku bulanan',
        updatedAt: _updatedAt,
      ),
      TransactionModel(
        id: 'tx-2',
        amount: 500000,
        categoryId: 'cat-makan',
        type: TransactionModel.typeExpense,
        date: DateTime(year, month, 18),
        note: 'Makan siang',
        updatedAt: _updatedAt,
      ),
    ];
  }

  static List<BudgetModel> _defaultBudgets(String monthKey) => [
    BudgetModel(
      id: 'budget-1',
      categoryId: 'cat-makan',
      month: monthKey,
      limitAmount: 750000,
      updatedAt: _updatedAt,
    ),
  ];

  void _checkReads() {
    if (failReads) {
      throw Exception('database sedang tidak tersedia');
    }
  }

  @override
  String generateId() => 'fake-id-${++_sequence}';

  // ==================== KATEGORI ====================

  @override
  Future<List<CategoryModel>> getCategories({String? type}) async {
    _checkReads();
    final result =
        _categories
            .where(
              (category) =>
                  type == null || type.isEmpty || category.type == type,
            )
            .toList()
          ..sort((a, b) {
            final byType = a.type.compareTo(b.type);
            return byType != 0 ? byType : a.name.compareTo(b.name);
          });
    return result;
  }

  @override
  Future<CategoryModel?> getCategoryById(String id) async {
    _checkReads();
    for (final category in _categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  @override
  Future<void> upsertCategory(CategoryModel category) async {
    final index = _categories.indexWhere((item) => item.id == category.id);
    if (index == -1) {
      _categories.add(category);
    } else {
      _categories[index] = category;
    }
  }

  @override
  Future<int> updateCategory(CategoryModel category) async {
    final index = _categories.indexWhere((item) => item.id == category.id);
    if (index == -1) return 0;
    _categories[index] = category.copyWith(
      syncStatus: CategoryModel.statusPending,
    );
    return 1;
  }

  @override
  Future<int> countTransactionsByCategory(String categoryId) async {
    _checkReads();
    return _transactions
        .where((transaction) => transaction.categoryId == categoryId)
        .length;
  }

  @override
  Future<int> deleteCategory(String id) async {
    final used = await countTransactionsByCategory(id);
    if (used > 0) {
      throw Exception('Kategori masih dipakai transaksi.');
    }
    _budgets.removeWhere((budget) => budget.categoryId == id);
    final before = _categories.length;
    _categories.removeWhere((category) => category.id == id);
    return before - _categories.length;
  }

  // ==================== TRANSAKSI ====================

  @override
  Future<void> upsertTransaction(TransactionModel transaction) async {
    final index = _transactions.indexWhere((item) => item.id == transaction.id);
    if (index == -1) {
      _transactions.add(transaction);
    } else {
      _transactions[index] = transaction;
    }
  }

  @override
  Future<List<TransactionModel>> getTransactions({
    String? month,
    String? type,
    String? categoryId,
  }) async {
    _checkReads();
    final result =
        _transactions.where((transaction) {
          if (month != null &&
              month.isNotEmpty &&
              transaction.monthKey != month) {
            return false;
          }
          if (type != null && type.isNotEmpty && transaction.type != type) {
            return false;
          }
          if (categoryId != null &&
              categoryId.isNotEmpty &&
              transaction.categoryId != categoryId) {
            return false;
          }
          return true;
        }).toList()..sort((a, b) {
          final byDate = b.date.compareTo(a.date);
          return byDate != 0 ? byDate : b.updatedAt.compareTo(a.updatedAt);
        });
    return result;
  }

  @override
  Future<TransactionModel?> getTransactionById(String id) async {
    _checkReads();
    for (final transaction in _transactions) {
      if (transaction.id == id) return transaction;
    }
    return null;
  }

  @override
  Future<int> updateTransaction(TransactionModel transaction) async {
    final index = _transactions.indexWhere((item) => item.id == transaction.id);
    if (index == -1) return 0;
    _transactions[index] = transaction.copyWith(
      syncStatus: TransactionModel.statusPending,
      updatedAt: DateTime.now(),
    );
    return 1;
  }

  @override
  Future<int> deleteTransaction(String id) async {
    final before = _transactions.length;
    _transactions.removeWhere((transaction) => transaction.id == id);
    return before - _transactions.length;
  }

  @override
  Future<Map<String, double>> getMonthlyTotals(String month) async {
    _checkReads();
    var income = 0.0;
    var expense = 0.0;
    for (final transaction in _transactions) {
      if (transaction.monthKey != month) continue;
      if (transaction.isIncome) {
        income += transaction.amount;
      } else {
        expense += transaction.amount;
      }
    }
    return {'income': income, 'expense': expense, 'balance': income - expense};
  }

  @override
  Future<Map<String, double>> getExpenseByCategory(String month) async {
    _checkReads();
    final result = <String, double>{};
    for (final transaction in _transactions) {
      if (transaction.monthKey != month || !transaction.isExpense) continue;
      result.update(
        transaction.categoryId,
        (value) => value + transaction.amount,
        ifAbsent: () => transaction.amount,
      );
    }
    return result;
  }

  // ==================== ANGGARAN ====================

  @override
  Future<BudgetModel> saveBudget(BudgetModel budget) async {
    final existing = await getBudgetByCategoryAndMonth(
      budget.categoryId,
      budget.month,
    );
    if (existing != null) {
      final updated = budget.copyWith(id: existing.id);
      final index = _budgets.indexWhere((item) => item.id == existing.id);
      _budgets[index] = updated;
      return updated;
    }
    _budgets.add(budget);
    return budget;
  }

  @override
  Future<List<BudgetModel>> getBudgetsByMonth(String month) async {
    _checkReads();
    return _budgets.where((budget) => budget.month == month).toList();
  }

  @override
  Future<BudgetModel?> getBudgetByCategoryAndMonth(
    String categoryId,
    String month,
  ) async {
    _checkReads();
    for (final budget in _budgets) {
      if (budget.categoryId == categoryId && budget.month == month) {
        return budget;
      }
    }
    return null;
  }

  @override
  Future<int> deleteBudget(String id) async {
    final before = _budgets.length;
    _budgets.removeWhere((budget) => budget.id == id);
    return before - _budgets.length;
  }

  @override
  Future<int> countPendingSyncItems() async {
    _checkReads();
    return pendingCount;
  }

  @override
  Future<void> close() async {}
}

/// Respons API tiruan yang sukses untuk GET kurs dan POST laporan bulanan.
MockClient buildMockApiClient({
  List<http.Request>? requests,
  String baseCode = 'IDR',
}) {
  return MockClient((request) async {
    requests?.add(request);
    if (request.method == 'GET') {
      return http.Response(
        jsonEncode({
          'result': 'success',
          'base_code': baseCode,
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
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    return http.Response(
      jsonEncode({'id': 101, ...body}),
      201,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
}
