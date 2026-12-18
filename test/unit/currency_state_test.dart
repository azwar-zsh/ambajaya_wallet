import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ambajaya_wallet/models/monthly_report.dart';
import 'package:ambajaya_wallet/services/currency_api_service.dart';
import 'package:ambajaya_wallet/state/currency_state.dart';
import 'package:ambajaya_wallet/storage/prefs_service.dart';

import '../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const report = MonthlyReport(
    userId: 'mahasiswa@kampus.ac.id',
    month: '2026-12',
    totalIncome: 1500000,
    totalExpense: 500000,
    currency: 'IDR',
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'fetchRates menyimpan hasil, status, dan cache shared_preferences',
    () async {
      final prefs = await PrefsService.init();
      final service = CurrencyApiService(client: buildMockApiClient());
      final state = CurrencyState(apiService: service, prefsService: prefs);
      state.addListener(() {});

      final rates = await state.fetchRates(baseCurrency: 'idr');

      expect(rates.baseCode, 'IDR');
      expect(state.lastRates, same(rates));
      expect(state.isFetchingRates, isFalse);
      expect(state.ratesErrorMessage, isNull);
      expect(state.isTimeout, isFalse);
      expect(jsonDecode(prefs.getCachedRatesJson()!)['base_code'], 'IDR');
      expect(prefs.getCachedRatesUpdatedAt(), rates.lastUpdateUtc);

      state.dispose();
      service.dispose();
    },
  );

  test('fetchRates mencatat error HTTP dan meneruskan ApiException', () async {
    final service = CurrencyApiService(
      client: MockClient((_) async => http.Response('error', 503)),
    );
    final state = CurrencyState(apiService: service);

    await expectLater(state.fetchRates(), throwsA(isA<ApiException>()));

    expect(state.isFetchingRates, isFalse);
    expect(state.isTimeout, isFalse);
    expect(state.ratesErrorMessage, contains('HTTP 503'));

    state.dispose();
    service.dispose();
  });

  test('fetchRates menandai timeout pada state', () async {
    final service = CurrencyApiService(
      timeout: const Duration(milliseconds: 10),
      client: MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return http.Response('{}', 200);
      }),
    );
    final state = CurrencyState(apiService: service);

    await expectLater(state.fetchRates(), throwsA(isA<ApiException>()));

    expect(state.isFetchingRates, isFalse);
    expect(state.isTimeout, isTrue);
    expect(state.ratesErrorMessage, contains('melebihi batas waktu'));

    state.dispose();
    service.dispose();
  });

  test(
    'sendMonthlyReport menyimpan laporan terkirim dan mereset status',
    () async {
      final service = CurrencyApiService(client: buildMockApiClient());
      final state = CurrencyState(apiService: service);

      final sent = await state.sendMonthlyReport(report);

      expect(sent, isNotNull);
      expect(sent!.id, 101);
      expect(state.isSendingReport, isFalse);
      expect(state.lastSentReport?.id, 101);
      expect(state.reportErrorMessage, isNull);

      state.dispose();
      service.dispose();
    },
  );

  test(
    'sendMonthlyReport mencatat error HTTP tanpa melempar exception',
    () async {
      final service = CurrencyApiService(
        client: MockClient((_) async => http.Response('gagal', 500)),
      );
      final state = CurrencyState(apiService: service);

      final sent = await state.sendMonthlyReport(report);

      expect(sent, isNull);
      expect(state.isSendingReport, isFalse);
      expect(state.lastSentReport, isNull);
      expect(state.reportErrorMessage, 'Gagal mengirim laporan (HTTP 500).');

      state.dispose();
      service.dispose();
    },
  );

  test('sendMonthlyReport memberi pesan khusus saat timeout', () async {
    final service = CurrencyApiService(
      timeout: const Duration(milliseconds: 10),
      client: MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return http.Response('{"id": 1}', 201);
      }),
    );
    final state = CurrencyState(apiService: service);

    final sent = await state.sendMonthlyReport(report);

    expect(sent, isNull);
    expect(
      state.reportErrorMessage,
      startsWith('Koneksi melebihi batas waktu:'),
    );

    state.dispose();
    service.dispose();
  });
}
