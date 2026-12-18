import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/budget_model.dart';
import '../models/category_model.dart';
import '../models/transaction_model.dart';

/// Helper database SQLite lokal untuk aplikasi AmbaJaya Wallet (KasKu).
///
/// Menyediakan tiga tabel (`categories`, `transactions`, `budgets`),
/// operasi CRUD berparameter (`whereArgs` / `?`), serta fungsi antrean
/// `sync_status` ('pending' -> 'synced') untuk integrasi Firestore.
class DatabaseHelper {
  DatabaseHelper({this.dbName = _defaultDbName});

  static const String _defaultDbName = 'ambajaya_wallet.db';
  static const int _dbVersion = 1;

  static const String tableCategories = 'categories';
  static const String tableTransactions = 'transactions';
  static const String tableBudgets = 'budgets';

  static final DatabaseHelper instance = DatabaseHelper();
  static const Uuid _uuid = Uuid();

  final String dbName;
  Database? _database;

  /// Membuat ID unik UUID v4 di sisi klien agar aman dari duplikasi saat sync.
  String generateId() => _uuid.v4();

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) return existing;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, dbName);

    return openDatabase(
      fullPath,
      version: _dbVersion,
      onConfigure: (db) async {
        // Catatan untuk Rendi: saat menarik data dari Firestore, simpan
        // `categories` terlebih dahulu sebelum `transactions` dan `budgets`.
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableCategories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL CHECK(type IN ('income', 'expense')),
        icon_key TEXT NOT NULL,
        color_value INTEGER NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE $tableTransactions (
        id TEXT PRIMARY KEY,
        amount REAL NOT NULL,
        category_id TEXT NOT NULL,
        type TEXT NOT NULL CHECK(type IN ('income', 'expense')),
        date TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        original_amount REAL,
        original_currency TEXT,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        updated_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES $tableCategories (id)
          ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE $tableBudgets (
        id TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        month TEXT NOT NULL,
        limit_amount REAL NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        updated_at TEXT NOT NULL,
        UNIQUE (category_id, month),
        FOREIGN KEY (category_id) REFERENCES $tableCategories (id)
          ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_transactions_date ON $tableTransactions (date)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_sync_status '
      'ON $tableTransactions (sync_status)',
    );
    await db.execute(
      'CREATE INDEX idx_budgets_month ON $tableBudgets (month)',
    );

    await _seedDefaultCategories(db);
  }

  Future<void> _seedDefaultCategories(Database db) async {
    const defaults = <CategoryModel>[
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
        id: 'cat-kos',
        name: 'Kos & Tagihan',
        type: CategoryModel.typeExpense,
        iconKey: 'housing',
        colorValue: 0xFF8E24AA,
      ),
      CategoryModel(
        id: 'cat-kuliah',
        name: 'Kebutuhan Kuliah',
        type: CategoryModel.typeExpense,
        iconKey: 'study',
        colorValue: 0xFFFB8C00,
      ),
      CategoryModel(
        id: 'cat-hiburan',
        name: 'Hiburan & Langganan',
        type: CategoryModel.typeExpense,
        iconKey: 'entertainment',
        colorValue: 0xFFD81B60,
      ),
      CategoryModel(
        id: 'cat-lain-keluar',
        name: 'Lainnya',
        type: CategoryModel.typeExpense,
        iconKey: 'other',
        colorValue: 0xFF607D8B,
      ),
      CategoryModel(
        id: 'cat-uang-saku',
        name: 'Uang Saku',
        type: CategoryModel.typeIncome,
        iconKey: 'allowance',
        colorValue: 0xFF43A047,
      ),
      CategoryModel(
        id: 'cat-gaji',
        name: 'Gaji / Freelance',
        type: CategoryModel.typeIncome,
        iconKey: 'salary',
        colorValue: 0xFF00897B,
      ),
      CategoryModel(
        id: 'cat-lain-masuk',
        name: 'Pemasukan Lain',
        type: CategoryModel.typeIncome,
        iconKey: 'income_other',
        colorValue: 0xFF3949AB,
      ),
    ];

    for (final category in defaults) {
      await db.insert(
        tableCategories,
        category.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  // ==================== CRUD KATEGORI ====================

  /// Menyimpan atau memperbarui kategori tanpa memicu efek delete foreign key.
  Future<void> upsertCategory(CategoryModel category) async {
    final db = await database;
    final affected = await db.update(
      tableCategories,
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
    if (affected == 0) {
      await db.insert(tableCategories, category.toMap());
    }
  }

  Future<List<CategoryModel>> getCategories({String? type}) async {
    final db = await database;
    final rows = type != null && type.isNotEmpty
        ? await db.query(
            tableCategories,
            where: 'type = ?',
            whereArgs: [type],
            orderBy: 'name ASC',
          )
        : await db.query(tableCategories, orderBy: 'type ASC, name ASC');

    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<CategoryModel?> getCategoryById(String id) async {
    final db = await database;
    final rows = await db.query(
      tableCategories,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return CategoryModel.fromMap(rows.first);
  }

  Future<int> updateCategory(CategoryModel category) async {
    final db = await database;
    final pendingCategory = category.copyWith(
      syncStatus: CategoryModel.statusPending,
    );
    return db.update(
      tableCategories,
      pendingCategory.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  /// Menghitung berapa transaksi yang masih memakai [categoryId].
  Future<int> countTransactionsByCategory(String categoryId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) FROM $tableTransactions WHERE category_id = ?',
      [categoryId],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<int> deleteCategory(String id) async {
    final db = await database;
    return db.delete(
      tableCategories,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ==================== CRUD TRANSAKSI ====================

  /// Menyimpan atau memperbarui transaksi (aman untuk sync ulang dari Firestore).
  Future<void> upsertTransaction(TransactionModel transaction) async {
    final db = await database;
    final affected = await db.update(
      tableTransactions,
      transaction.toMap(),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
    if (affected == 0) {
      await db.insert(tableTransactions, transaction.toMap());
    }
  }

  Future<List<TransactionModel>> getTransactions({
    String? month,
    String? type,
    String? categoryId,
  }) async {
    final db = await database;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (month != null && month.isNotEmpty) {
      // Format tanggal ISO-8601 ('YYYY-MM-DDT...'), sehingga prefix 'YYYY-MM%' akurat.
      whereClauses.add('date LIKE ?');
      whereArgs.add('$month%');
    }
    if (type != null && type.isNotEmpty) {
      whereClauses.add('type = ?');
      whereArgs.add(type);
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      whereClauses.add('category_id = ?');
      whereArgs.add(categoryId);
    }

    final rows = await db.query(
      tableTransactions,
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy: 'date DESC, updated_at DESC',
    );
    return rows.map(TransactionModel.fromMap).toList();
  }

  Future<TransactionModel?> getTransactionById(String id) async {
    final db = await database;
    final rows = await db.query(
      tableTransactions,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return TransactionModel.fromMap(rows.first);
  }

  Future<int> updateTransaction(TransactionModel transaction) async {
    final db = await database;
    final pendingTx = transaction.copyWith(
      syncStatus: TransactionModel.statusPending,
      updatedAt: DateTime.now(),
    );
    return db.update(
      tableTransactions,
      pendingTx.toMap(),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
  }

  Future<int> deleteTransaction(String id) async {
    final db = await database;
    return db.delete(
      tableTransactions,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Mengembalikan total pemasukan, pengeluaran, dan saldo untuk bulan 'YYYY-MM'.
  Future<Map<String, double>> getMonthlyTotals(String month) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT type, COALESCE(SUM(amount), 0) AS total
      FROM $tableTransactions
      WHERE date LIKE ?
      GROUP BY type
      ''',
      ['$month%'],
    );

    var income = 0.0;
    var expense = 0.0;
    for (final row in rows) {
      final type = row['type'] as String?;
      final total = (row['total'] as num?)?.toDouble() ?? 0.0;
      if (type == TransactionModel.typeIncome) {
        income = total;
      } else if (type == TransactionModel.typeExpense) {
        expense = total;
      }
    }

    return {
      'income': income,
      'expense': expense,
      'balance': income - expense,
    };
  }

  /// Mengembalikan total pengeluaran per category_id untuk bulan 'YYYY-MM'.
  Future<Map<String, double>> getExpenseByCategory(String month) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT category_id, COALESCE(SUM(amount), 0) AS total
      FROM $tableTransactions
      WHERE date LIKE ? AND type = ?
      GROUP BY category_id
      ''',
      ['$month%', TransactionModel.typeExpense],
    );

    final result = <String, double>{};
    for (final row in rows) {
      final categoryId = row['category_id'] as String?;
      if (categoryId != null && categoryId.isNotEmpty) {
        result[categoryId] = (row['total'] as num?)?.toDouble() ?? 0.0;
      }
    }
    return result;
  }

  // ==================== CRUD ANGGARAN ====================

  /// Menyimpan atau memperbarui anggaran per kombinasi (category_id, month).
  Future<BudgetModel> saveBudget(BudgetModel budget) async {
    final db = await database;
    final existing = await getBudgetByCategoryAndMonth(
      budget.categoryId,
      budget.month,
    );

    if (existing != null) {
      final updated = budget.copyWith(id: existing.id);
      await db.update(
        tableBudgets,
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [existing.id],
      );
      return updated;
    }

    await db.insert(tableBudgets, budget.toMap());
    return budget;
  }

  Future<List<BudgetModel>> getBudgetsByMonth(String month) async {
    final db = await database;
    final rows = await db.query(
      tableBudgets,
      where: 'month = ?',
      whereArgs: [month],
    );
    return rows.map(BudgetModel.fromMap).toList();
  }

  Future<BudgetModel?> getBudgetByCategoryAndMonth(
    String categoryId,
    String month,
  ) async {
    final db = await database;
    final rows = await db.query(
      tableBudgets,
      where: 'category_id = ? AND month = ?',
      whereArgs: [categoryId, month],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return BudgetModel.fromMap(rows.first);
  }

  Future<int> deleteBudget(String id) async {
    final db = await database;
    return db.delete(
      tableBudgets,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ==================== KONTRAK SINKRONISASI OFFLINE-FIRST ====================

  Future<List<CategoryModel>> getPendingCategories() async {
    final db = await database;
    final rows = await db.query(
      tableCategories,
      where: 'sync_status = ?',
      whereArgs: [CategoryModel.statusPending],
    );
    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<int> markCategorySynced(String id) async {
    final db = await database;
    return db.update(
      tableCategories,
      {'sync_status': CategoryModel.statusSynced},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<TransactionModel>> getPendingTransactions() async {
    final db = await database;
    final rows = await db.query(
      tableTransactions,
      where: 'sync_status = ?',
      whereArgs: [TransactionModel.statusPending],
      orderBy: 'updated_at ASC',
    );
    return rows.map(TransactionModel.fromMap).toList();
  }

  Future<int> markTransactionSynced(String id) async {
    final db = await database;
    return db.update(
      tableTransactions,
      {'sync_status': TransactionModel.statusSynced},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<BudgetModel>> getPendingBudgets() async {
    final db = await database;
    final rows = await db.query(
      tableBudgets,
      where: 'sync_status = ?',
      whereArgs: [BudgetModel.statusPending],
    );
    return rows.map(BudgetModel.fromMap).toList();
  }

  Future<int> markBudgetSynced(String id) async {
    final db = await database;
    return db.update(
      tableBudgets,
      {'sync_status': BudgetModel.statusSynced},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Menghitung total item yang masih menunggu sinkronisasi ke Firestore.
  Future<int> countPendingSyncItems() async {
    final db = await database;
    final c = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM $tableCategories WHERE sync_status = ?',
            [CategoryModel.statusPending],
          ),
        ) ??
        0;
    final t = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM $tableTransactions WHERE sync_status = ?',
            [TransactionModel.statusPending],
          ),
        ) ??
        0;
    final b = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM $tableBudgets WHERE sync_status = ?',
            [BudgetModel.statusPending],
          ),
        ) ??
        0;
    return c + t + b;
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}