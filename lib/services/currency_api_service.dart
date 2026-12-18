import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/currency_rates.dart';
import '../models/monthly_report.dart';

/// Exception khusus untuk error permintaan REST API.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.isTimeout = false});

  final String message;
  final int? statusCode;
  final bool isTimeout;

  @override
  String toString() => message;
}

/// Service REST API terpisah untuk kurs mata uang (GET) dan laporan bulanan (POST).
///
/// Endpoint publik tanpa kunci:
/// - GET  https://open.er-api.com/v6/latest/{base}
/// - POST https://jsonplaceholder.typicode.com/posts (simulasi operasi tulis)
class CurrencyApiService {
  CurrencyApiService({
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null;

  static const String _ratesBaseUrl = 'https://open.er-api.com/v6/latest';
  static const String _reportUrl = 'https://jsonplaceholder.typicode.com/posts';

  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

  /// Mengambil kurs terbaru terhadap [baseCurrency] (GET).
  Future<CurrencyRates> fetchRates({String baseCurrency = 'IDR'}) async {
    final code = baseCurrency.trim().toUpperCase();
    final uri = Uri.parse('$_ratesBaseUrl/$code');

    try {
      final response = await _client.get(uri).timeout(timeout);

      if (response.statusCode != 200) {
        throw ApiException(
          'Gagal memuat kurs (HTTP ${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }

      if (response.body.trim().isEmpty) {
        throw const ApiException('Data kurs dari server kosong.');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const ApiException('Format respons kurs tidak valid.');
      }

      if (decoded['result'] == 'error') {
        final errorType = decoded['error-type']?.toString() ?? 'tidak diketahui';
        throw ApiException('Server kurs mengembalikan error: $errorType.');
      }

      return CurrencyRates.fromJson(decoded);
    } on TimeoutException {
      throw const ApiException(
        'Permintaan kurs melebihi batas waktu. Coba lagi.',
        isTimeout: true,
      );
    } on ApiException {
      rethrow;
    } on FormatException catch (e) {
      throw ApiException('Format data kurs tidak valid: ${e.message}');
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server kurs. Periksa koneksi internet.',
      );
    } catch (_) {
      throw const ApiException('Terjadi kesalahan jaringan saat memuat kurs.');
    }
  }

  /// Mengirim simulasi laporan bulanan ke JSONPlaceholder (POST).
  Future<MonthlyReport> sendMonthlyReport(MonthlyReport report) async {
    final uri = Uri.parse(_reportUrl);

    try {
      final response = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json; charset=UTF-8'},
            body: jsonEncode(report.toJson()),
          )
          .timeout(timeout);

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw ApiException(
          'Gagal mengirim laporan (HTTP ${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }

      if (response.body.trim().isEmpty) {
        throw const ApiException('Respons server laporan kosong.');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const ApiException('Format respons laporan tidak valid.');
      }

      return MonthlyReport.fromJson(decoded);
    } on TimeoutException {
      throw const ApiException(
        'Pengiriman laporan melebihi batas waktu. Coba lagi.',
        isTimeout: true,
      );
    } on ApiException {
      rethrow;
    } on FormatException catch (e) {
      throw ApiException('Format respons laporan tidak valid: ${e.message}');
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server laporan. Periksa koneksi internet.',
      );
    } catch (_) {
      throw const ApiException('Terjadi kesalahan jaringan saat mengirim laporan.');
    }
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
