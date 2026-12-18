import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../models/budget_model.dart';
import '../models/category_model.dart';
import '../pages/app_ui_helpers.dart';
import '../storage/database_helper.dart';

/// Satu baris anggaran beserta realisasi pengeluarannya pada bulan aktif.
class BudgetProgressItem {
  const BudgetProgressItem({
    required this.budget,
    required this.category,
    required this.spent,
  });

  final BudgetModel budget;
  final CategoryModel? category;
  final double spent;

  double get limit => budget.limitAmount;
  double get ratio => limit > 0 ? spent / limit : 0.0;
  double get remaining => limit - spent;
  bool get isOver => spent > limit;
  bool get isNear => !isOver && ratio >= 0.8;
}

/// State anggaran bulanan yang terhubung ke SQLite melalui [DatabaseHelper].
class BudgetState extends ChangeNotifier {
  BudgetState({DatabaseHelper? database, String? initialMonthKey})
      : _db = database ?? DatabaseHelper.instance,
        _monthKey = initialMonthKey ?? AppUiHelpers.currentMonthKey();

  final DatabaseHelper _db;

  String _monthKey;
  bool _isLoading = true;
  String? _errorMessage;
  List<BudgetProgressItem> _items = const [];
  List<CategoryModel> _expenseCategories = const [];
  double _totalLimit = 0;
  double _totalSpent = 0;
  int _overBudgetCount = 0;
  int _loadToken = 0;
  bool _disposed = false;

  String get monthKey => _monthKey;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<BudgetProgressItem> get items => _items;
  List<CategoryModel> get expenseCategories => _expenseCategories;
  double get totalLimit => _totalLimit;
  double get totalSpent => _totalSpent;
  int get overBudgetCount => _overBudgetCount;

  String generateBudgetId() => _db.generateId();

  Future<void> load() async {
    final token = ++_loadToken;
    final requestedMonth = _monthKey;
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      final categories = await _db.getCategories(
        type: CategoryModel.typeExpense,
      );
      final budgets = await _db.getBudgetsByMonth(requestedMonth);
      final spentByCategory = await _db.getExpenseByCategory(requestedMonth);
      if (token != _loadToken) return;

      final categoryMap = <String, CategoryModel>{
        for (final category in categories) category.id: category,
      };

      var totalLimit = 0.0;
      var totalSpent = 0.0;
      var overCount = 0;
      final items = <BudgetProgressItem>[];

      for (final budget in budgets) {
        final spent = spentByCategory[budget.categoryId] ?? 0.0;
        totalLimit += budget.limitAmount;
        totalSpent += spent;
        if (spent > budget.limitAmount) {
          overCount++;
        }
        items.add(
          BudgetProgressItem(
            budget: budget,
            category: categoryMap[budget.categoryId],
            spent: spent,
          ),
        );
      }

      items.sort((a, b) {
        final nameA = a.category?.name ?? '';
        final nameB = b.category?.name ?? '';
        return nameA.compareTo(nameB);
      });

      _expenseCategories = List.unmodifiable(categories);
      _items = List.unmodifiable(items);
      _totalLimit = totalLimit;
      _totalSpent = totalSpent;
      _overBudgetCount = overCount;
      _isLoading = false;
    } catch (e) {
      if (token != _loadToken) return;
      _errorMessage = 'Gagal memuat anggaran: $e';
      _isLoading = false;
    }
    _notifySafely();
  }

  Future<void> setMonth(String monthKey) async {
    if (monthKey == _monthKey) return;
    _monthKey = monthKey;
    await load();
  }

  Future<void> saveBudget(BudgetModel budget) async {
    await _db.saveBudget(budget);
    await load();
  }

  Future<void> deleteBudget(String id) async {
    await _db.deleteBudget(id);
    await load();
  }

  void _notifySafely() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
