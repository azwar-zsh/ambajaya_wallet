/// Model transaksi pemasukan atau pengeluaran.
///
/// ID menggunakan UUID yang dibuat di klien agar aman dari duplikasi saat sinkronisasi.
class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.amount,
    required this.categoryId,
    required this.type,
    required this.date,
    this.note = '',
    this.originalAmount,
    this.originalCurrency,
    this.syncStatus = statusPending,
    required this.updatedAt,
  });

  static const String typeIncome = 'income';
  static const String typeExpense = 'expense';

  static const String statusPending = 'pending';
  static const String statusSynced = 'synced';

  final String id;

  /// Nominal transaksi dalam Rupiah (hasil konversi bila dicatat dari mata uang asing).
  final double amount;
  final String categoryId;

  /// Bernilai 'income' atau 'expense'.
  final String type;
  final DateTime date;
  final String note;

  /// Nilai opsional sebelum konversi bila transaksi memakai mata uang asing.
  final double? originalAmount;
  final String? originalCurrency;

  /// Status sinkronisasi offline-first: 'pending' atau 'synced'.
  final String syncStatus;
  final DateTime updatedAt;

  bool get isIncome => type == typeIncome;
  bool get isExpense => type == typeExpense;
  bool get isPending => syncStatus == statusPending;
  bool get isSynced => syncStatus == statusSynced;
  bool get isForeignCurrency =>
      originalAmount != null &&
      originalCurrency != null &&
      originalCurrency!.isNotEmpty;

  /// Kunci bulan format 'YYYY-MM' untuk mempermudah filter transaksi per bulan.
  String get monthKey =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  factory TransactionModel.fromMap(Map<String, dynamic> map) {
    return TransactionModel(
      id: map['id']?.toString() ?? '',
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      categoryId: map['category_id']?.toString() ?? '',
      type: map['type']?.toString() ?? typeExpense,
      date: DateTime.tryParse(map['date']?.toString() ?? '') ?? DateTime.now(),
      note: map['note']?.toString() ?? '',
      originalAmount: (map['original_amount'] as num?)?.toDouble(),
      originalCurrency: map['original_currency']?.toString(),
      syncStatus: map['sync_status']?.toString() ?? statusPending,
      updatedAt:
          DateTime.tryParse(map['updated_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'amount': amount,
      'category_id': categoryId,
      'type': type,
      'date': date.toIso8601String(),
      'note': note,
      'original_amount': originalAmount,
      'original_currency': originalCurrency,
      'sync_status': syncStatus,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  TransactionModel copyWith({
    String? id,
    double? amount,
    String? categoryId,
    String? type,
    DateTime? date,
    String? note,
    double? originalAmount,
    String? originalCurrency,
    bool clearOriginalCurrency = false,
    String? syncStatus,
    DateTime? updatedAt,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      categoryId: categoryId ?? this.categoryId,
      type: type ?? this.type,
      date: date ?? this.date,
      note: note ?? this.note,
      originalAmount: clearOriginalCurrency
          ? null
          : (originalAmount ?? this.originalAmount),
      originalCurrency: clearOriginalCurrency
          ? null
          : (originalCurrency ?? this.originalCurrency),
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}