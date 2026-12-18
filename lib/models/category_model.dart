/// Model kategori pemasukan atau pengeluaran.
class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    required this.type,
    required this.iconKey,
    required this.colorValue,
    this.syncStatus = statusPending,
  });

  static const String typeIncome = 'income';
  static const String typeExpense = 'expense';

  static const String statusPending = 'pending';
  static const String statusSynced = 'synced';

  final String id;
  final String name;

  /// Bernilai 'income' atau 'expense'.
  final String type;

  /// Kata kunci ikon (bukan codePoint) agar aman saat icon tree-shaking build release.
  final String iconKey;

  /// Nilai warna ARGB, misalnya 0xFF4CAF50.
  final int colorValue;

  /// Status sinkronisasi offline-first: 'pending' atau 'synced'.
  final String syncStatus;

  bool get isIncome => type == typeIncome;
  bool get isExpense => type == typeExpense;
  bool get isPending => syncStatus == statusPending;
  bool get isSynced => syncStatus == statusSynced;

  factory CategoryModel.fromMap(Map<String, dynamic> map) {
    return CategoryModel(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      type: map['type']?.toString() ?? typeExpense,
      iconKey: map['icon_key']?.toString() ?? 'other',
      colorValue: (map['color_value'] as num?)?.toInt() ?? 0xFF607D8B,
      syncStatus: map['sync_status']?.toString() ?? statusPending,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'icon_key': iconKey,
      'color_value': colorValue,
      'sync_status': syncStatus,
    };
  }

  CategoryModel copyWith({
    String? id,
    String? name,
    String? type,
    String? iconKey,
    int? colorValue,
    String? syncStatus,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      iconKey: iconKey ?? this.iconKey,
      colorValue: colorValue ?? this.colorValue,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }
}