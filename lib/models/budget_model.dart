/// Model anggaran bulanan per kategori.
class BudgetModel {
  const BudgetModel({
    required this.id,
    required this.categoryId,
    required this.month,
    required this.limitAmount,
    this.syncStatus = statusPending,
    required this.updatedAt,
  });

  static const String statusPending = 'pending';
  static const String statusSynced = 'synced';

  final String id;
  final String categoryId;

  /// Format bulan 'YYYY-MM', misalnya '2026-12'.
  final String month;

  /// Batas anggaran bulanan dalam Rupiah.
  final double limitAmount;

  /// Status sinkronisasi offline-first: 'pending' atau 'synced'.
  final String syncStatus;
  final DateTime updatedAt;

  bool get isPending => syncStatus == statusPending;
  bool get isSynced => syncStatus == statusSynced;

  factory BudgetModel.fromMap(Map<String, dynamic> map) {
    return BudgetModel(
      id: map['id']?.toString() ?? '',
      categoryId: map['category_id']?.toString() ?? '',
      month: map['month']?.toString() ?? '',
      limitAmount: (map['limit_amount'] as num?)?.toDouble() ?? 0,
      syncStatus: map['sync_status']?.toString() ?? statusPending,
      updatedAt:
          DateTime.tryParse(map['updated_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'category_id': categoryId,
      'month': month,
      'limit_amount': limitAmount,
      'sync_status': syncStatus,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  BudgetModel copyWith({
    String? id,
    String? categoryId,
    String? month,
    double? limitAmount,
    String? syncStatus,
    DateTime? updatedAt,
  }) {
    return BudgetModel(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      month: month ?? this.month,
      limitAmount: limitAmount ?? this.limitAmount,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}