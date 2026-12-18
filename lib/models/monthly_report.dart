/// Model payload laporan bulanan untuk simulasi POST ke JSONPlaceholder.
class MonthlyReport {
  const MonthlyReport({
    this.id,
    required this.userId,
    required this.month,
    required this.totalIncome,
    required this.totalExpense,
    required this.currency,
    this.note,
  });

  final int? id;
  final String userId;

  /// Format bulan 'YYYY-MM', misalnya '2026-12'.
  final String month;
  final double totalIncome;
  final double totalExpense;
  final String currency;
  final String? note;

  double get balance => totalIncome - totalExpense;

  factory MonthlyReport.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final parsedId = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');

    return MonthlyReport(
      id: parsedId,
      userId: json['userId']?.toString() ?? '',
      month: json['month']?.toString() ?? '',
      totalIncome: (json['totalIncome'] as num?)?.toDouble() ?? 0,
      totalExpense: (json['totalExpense'] as num?)?.toDouble() ?? 0,
      currency: json['currency']?.toString() ?? 'IDR',
      note: json['note']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    final data = <String, dynamic>{
      'userId': userId,
      'month': month,
      'totalIncome': totalIncome,
      'totalExpense': totalExpense,
      'balance': balance,
      'currency': currency,
    };
    if (id != null) {
      data['id'] = id;
    }
    if (note != null && note!.isNotEmpty) {
      data['note'] = note;
    }
    return data;
  }
}
