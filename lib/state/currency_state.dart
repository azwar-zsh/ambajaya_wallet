import 'dart:convert';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../models/currency_rates.dart';
import '../models/monthly_report.dart';
import '../services/currency_api_service.dart';
import '../storage/prefs_service.dart';

/// State konsumsi REST API kurs mata uang (GET) dan pengiriman laporan (POST).
///
/// Future kurs tetap dikembalikan agar [FutureBuilder] di halaman dapat
/// menampilkan kondisi loading, error, kosong, dan timeout. State ini menyimpan
/// hasil terakhir, status operasi tulis, serta cache kurs di shared_preferences.
class CurrencyState extends ChangeNotifier {
  CurrencyState({
    CurrencyApiService? apiService,
    this.prefsService,
  }) : _apiService = apiService ?? CurrencyApiService(),
       _ownsApiService = apiService == null;

  final CurrencyApiService _apiService;
  final bool _ownsApiService;
  final PrefsService? prefsService;

  CurrencyRates? _lastRates;
  bool _isFetchingRates = false;
  String? _ratesErrorMessage;
  bool _isTimeout = false;

  bool _isSendingReport = false;
  String? _reportErrorMessage;
  MonthlyReport? _lastSentReport;

  bool _disposed = false;

  CurrencyRates? get lastRates => _lastRates;
  bool get isFetchingRates => _isFetchingRates;
  String? get ratesErrorMessage => _ratesErrorMessage;
  bool get isTimeout => _isTimeout;

  bool get isSendingReport => _isSendingReport;
  String? get reportErrorMessage => _reportErrorMessage;
  MonthlyReport? get lastSentReport => _lastSentReport;

  /// Waktu pembaruan kurs terakhir yang tersimpan di cache lokal.
  String? get cachedUpdatedAt => prefsService?.getCachedRatesUpdatedAt();

  /// Memuat kurs dari open.er-api.com (GET) dan mengembalikan Future untuk
  /// dikonsumsi [FutureBuilder].
  Future<CurrencyRates> fetchRates({String baseCurrency = 'IDR'}) async {
    final code = baseCurrency.trim().toUpperCase();
    _isFetchingRates = true;
    _ratesErrorMessage = null;
    _isTimeout = false;

    try {
      final rates = await _apiService.fetchRates(baseCurrency: code);
      _lastRates = rates;
      _isFetchingRates = false;
      await prefsService?.saveCachedRates(
        jsonEncode(rates.toJson()),
        rates.lastUpdateUtc,
      );
      _notifySafely();
      return rates;
    } on ApiException catch (error) {
      _isFetchingRates = false;
      _ratesErrorMessage = error.message;
      _isTimeout = error.isTimeout;
      _notifySafely();
      rethrow;
    } catch (error) {
      _isFetchingRates = false;
      _isTimeout = false;
      _ratesErrorMessage = 'Gagal memuat kurs: $error';
      _notifySafely();
      throw ApiException(_ratesErrorMessage!);
    }
  }

  /// Mengirim laporan bulanan sebagai simulasi operasi tulis (POST) ke
  /// JSONPlaceholder. Mengembalikan null bila gagal (pesan ada di state).
  Future<MonthlyReport?> sendMonthlyReport(MonthlyReport report) async {
    if (_isSendingReport) return null;
    _isSendingReport = true;
    _reportErrorMessage = null;
    _lastSentReport = null;
    _notifySafely();

    try {
      final sent = await _apiService.sendMonthlyReport(report);
      _isSendingReport = false;
      _lastSentReport = sent;
      _notifySafely();
      return sent;
    } on ApiException catch (error) {
      _isSendingReport = false;
      _reportErrorMessage = error.isTimeout
          ? 'Koneksi melebihi batas waktu: ${error.message}'
          : error.message;
      _notifySafely();
      return null;
    } catch (_) {
      _isSendingReport = false;
      _reportErrorMessage = 'Gagal mengirim simulasi laporan bulanan.';
      _notifySafely();
      return null;
    }
  }

  void _notifySafely() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_ownsApiService) {
      _apiService.dispose();
    }
    super.dispose();
  }
}
