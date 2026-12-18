/// Model data kurs mata uang dari endpoint open.er-api.com.
class CurrencyRates {
  const CurrencyRates({
    required this.baseCode,
    required this.lastUpdateUtc,
    required this.rates,
  });

  final String baseCode;
  final String lastUpdateUtc;

  /// Nilai tukar 1 unit [baseCode] terhadap mata uang lain.
  final Map<String, double> rates;

  factory CurrencyRates.fromJson(Map<String, dynamic> json) {
    final baseCode = json['base_code'];
    if (baseCode is! String || baseCode.trim().isEmpty) {
      throw const FormatException('Kode mata uang dasar tidak valid.');
    }

    final rawRates = json['rates'];
    if (rawRates is! Map<String, dynamic> || rawRates.isEmpty) {
      throw const FormatException('Data kurs kosong atau tidak valid.');
    }

    final parsedRates = <String, double>{};
    rawRates.forEach((key, value) {
      if (value is num && value.isFinite) {
        parsedRates[key.toUpperCase()] = value.toDouble();
      }
    });

    if (parsedRates.isEmpty) {
      throw const FormatException('Daftar kurs mata uang kosong.');
    }

    return CurrencyRates(
      baseCode: baseCode.toUpperCase(),
      lastUpdateUtc: json['time_last_update_utc'] as String? ?? '-',
      rates: parsedRates,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'base_code': baseCode,
      'time_last_update_utc': lastUpdateUtc,
      'rates': rates,
    };
  }

  /// Mengonversi [amount] dari [fromCurrency] ke [baseCode] (contoh: USD ke IDR).
  double? convertToBase(double amount, String fromCurrency) {
    final code = fromCurrency.toUpperCase();
    if (code == baseCode.toUpperCase()) return amount;
    final rate = rates[code];
    if (rate == null || rate == 0) return null;
    return amount / rate;
  }

  /// Mengonversi [amount] dari [baseCode] ke [toCurrency] (contoh: IDR ke USD).
  double? convertFromBase(double amount, String toCurrency) {
    final code = toCurrency.toUpperCase();
    if (code == baseCode.toUpperCase()) return amount;
    final rate = rates[code];
    if (rate == null) return null;
    return amount * rate;
  }
}
