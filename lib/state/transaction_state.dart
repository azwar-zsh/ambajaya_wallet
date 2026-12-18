import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../models/category_model.dart';
import '../models/transaction_model.dart';
import '../pages/app_ui_helpers.dart';
import '../storage/database_helper.dart';

/// State transaksi, kategori, dan ringkasan bulanan yang terhubung ke SQLite.
class TransactionState extends ChangeNotifier {
  TransactionState({DatabaseHelper? database, String? initialMonthKey})
      : _db = database ?? DatabaseHelper.instance,
        _monthKey = initialMonthKey ?? AppUiHelpers.currentMonthKey();

  final DatabaseHelper _db;

  String _monthKey;
  String? _selectedType;
  bool _isLoading = true;
  String? _errorMessage;
  List<CategoryModel> _categories = const [];
  Map<String, CategoryModel> _categoriesById = const {};
  List<TransactionModel> _allTransactions = const [];
  List<TransactionModel> _transactions = const [];
  List<TransactionModel> _recentTransactions = const [];
  Map<String, double> _expenseByCategory = const {};
  double _totalIncome = 0;
  double _totalExpense = 0;
  double _balance = 0;
  int _pendingSyncCount = 0;
  int _loadToken = 0;
  bool _disposed = false;

  String get monthKey => _monthKey;
  String? get selectedType => _selectedType;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  List<CategoryModel> get categories => _categories;
  Map<String, CategoryModel> get categoryMap => _categoriesById;

  /// Transaksi bulan aktif sesuai filter jenis yang dipilih.
  List<TransactionModel> get transactions => _transactions;
  List<TransactionModel> get recentTransactions => _recentTransactions;
  Map<String, double> get expenseByCategory => _expenseByCategory;
  double get totalIncome => _totalIncome;
  double get totalExpense => _totalExpense;
  double get balance => _balance;
  int get pendingSyncCount => _pendingSyncCount;

  /// Memuat seluruh data keuangan bulan aktif dalam satu alur yang konsisten.
  Future<void> load() async {
    final token = ++_loadToken;
    final requestedMonth = _monthKey;
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      final categories = await _db.getCategories();
      final totals = await _db.getMonthlyTotals(requestedMonth);
      final expenseByCategory = await _db.getExpenseByCategory(requestedMonth);
      final allTransactions = await _db.getTransactions(month: requestedMonth);
      final pendingCount = await _db.countPendingSyncItems();
      if (token != _loadToken) return;

      _categories = List.unmodifiable(categories);
      _categoriesById = Map.unmodifiable({
        for (final category in categories) category.id: category,
      });
      _allTransactions = List.unmodifiable(allTransactions);
      _transactions = _applyTypeFilter();
      _recentTransactions = List.unmodifiable(
        allTransactions.take(5).toList(growable: false),
      );
      _expenseByCategory = Map.unmodifiable(expenseByCategory);
      _totalIncome = totals['income'] ?? 0;
      _totalExpense = totals['expense'] ?? 0;
      _balance = totals['balance'] ?? 0;
      _pendingSyncCount = pendingCount;
      _isLoading = false;
    } catch (e) {
      if (token != _loadToken) return;
      _errorMessage = 'Gagal memuat data keuangan: $e';
      _isLoading = false;
    }
    _notifySafely();
  }

  Future<void> setMonth(String monthKey) async {
    if (monthKey == _monthKey) return;
    _monthKey = monthKey;
    await load();
  }

  /// Mengganti filter jenis transaksi tanpa memuat ulang database.
  void setTypeFilter(String? type) {
    if (_selectedType == type) return;
    _selectedType = type;
    _transactions = _applyTypeFilter();
    _notifySafely();
  }

  List<TransactionModel> _applyTypeFilter() {
    final type = _selectedType;
    if (type == null) return _allTransactions;
    return List.unmodifiable(
      _allTransactions.where((transaction) => transaction.type == type),
    );
  }

  CategoryModel? categoryById(String? id) {
    if (id == null) return null;
    return _categoriesById[id];
  }

  String generateTransactionId() => _db.generateId();

  String generateCategoryId() => _db.generateId();

  Future<List<CategoryModel>> fetchCategories() => _db.getCategories();

  Future<CategoryModel?> fetchCategoryById(String id) =>
      _db.getCategoryById(id);

  Future<TransactionModel?> fetchTransactionById(String id) =>
      _db.getTransactionById(id);

  Future<void> addTransaction(TransactionModel transaction) async {
    await _db.upsertTransaction(transaction);
    await load();
  }

  Future<void> updateTransaction(TransactionModel transaction) async {
    await _db.updateTransaction(transaction);
    await load();
  }

  Future<void> deleteTransaction(String id) async {
    await _db.deleteTransaction(id);
    await load();
  }

  Future<int> countTransactionsByCategory(String categoryId) =>
      _db.countTransactionsByCategory(categoryId);

  Future<void> addCategory(CategoryModel category) async {
    await _db.upsertCategory(category);
    await load();
  }

  Future<void> updateCategory(CategoryModel category) async {
    await _db.updateCategory(category);
    await load();
  }

  Future<void> deleteCategory(String categoryId) async {
    await _db.deleteCategory(categoryId);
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
