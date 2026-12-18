import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ambajaya_wallet/models/monthly_report.dart';
import 'package:ambajaya_wallet/services/currency_api_service.dart';

Map<String, dynamic> _validRatesResponse({String baseCode = 'IDR'}) => {
  'result': 'success',
  'base_code': baseCode,
  'time_last_update_utc': 'Fri, 18 Dec 2026 00:00:00 +0000',
  'rates': {'IDR': 1, 'USD': 0.000062, 'SGD': 0.000084},
};

void main() {
  group('CurrencyApiService.fetchRates', () {
    test('memanggil endpoint GET yang benar dan mem-parsing respons', () async {
      late http.Request captured;
      final service = CurrencyApiService(
        client: MockClient((request) async {
          captured = request;
          return http.Response(jsonEncode(_validRatesResponse()), 200);
        }),
      );

      final rates = await service.fetchRates(baseCurrency: ' idr ');

      expect(captured.method, 'GET');
      expect(captured.url.toString(), 'https://open.er-api.com/v6/latest/IDR');
      expect(rates.baseCode, 'IDR');
      expect(rates.rates['USD'], 0.000062);
      service.dispose();
    });

    test('melempar ApiException dengan statusCode saat HTTP gagal', () async {
      final service = CurrencyApiService(
        client: MockClient((_) async => http.Response('error', 503)),
      );

      await expectLater(
        service.fetchRates(),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'statusCode', 503)
              .having((error) => error.isTimeout, 'isTimeout', isFalse),
        ),
      );
      service.dispose();
    });

    test('melempar ApiException timeout saat melewati batas waktu', () async {
      final service = CurrencyApiService(
        timeout: const Duration(milliseconds: 10),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          return http.Response(jsonEncode(_validRatesResponse()), 200);
        }),
      );

      await expectLater(
        service.fetchRates(),
        throwsA(
          isA<ApiException>()
              .having((error) => error.isTimeout, 'isTimeout', isTrue)
              .having(
                (error) => error.message,
                'message',
                contains('melebihi batas waktu'),
              ),
        ),
      );
      service.dispose();
    });

    test(
      'menolak body kosong, JSON rusak, dan payload kurs tidak valid',
      () async {
        final responses = [
          http.Response('', 200),
          http.Response('bukan json', 200),
          http.Response(
            jsonEncode({'result': 'success', 'base_code': 'IDR', 'rates': {}}),
            200,
          ),
        ];
        var index = 0;
        final service = CurrencyApiService(
          client: MockClient((_) async => responses[index++]),
        );

        for (var i = 0; i < responses.length; i++) {
          await expectLater(service.fetchRates(), throwsA(isA<ApiException>()));
        }
        service.dispose();
      },
    );

    test('menolak respons server dengan result error', () async {
      final service = CurrencyApiService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'result': 'error', 'error-type': 'unsupported-code'}),
            200,
          ),
        ),
      );

      await expectLater(
        service.fetchRates(baseCurrency: 'XYZ'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            contains('unsupported-code'),
          ),
        ),
      );
      service.dispose();
    });
  });

  group('CurrencyApiService.sendMonthlyReport', () {
    const report = MonthlyReport(
      userId: 'mahasiswa@kampus.ac.id',
      month: '2026-12',
      totalIncome: 1500000,
      totalExpense: 500000,
      currency: 'IDR',
      note: 'Simulasi laporan',
    );

    test('mengirim POST JSON dan mem-parsing respons', () async {
      late http.Request captured;
      final service = CurrencyApiService(
        client: MockClient((request) async {
          captured = request;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({'id': 101, ...body}),
            201,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final sent = await service.sendMonthlyReport(report);

      expect(captured.method, 'POST');
      expect(
        captured.url.toString(),
        'https://jsonplaceholder.typicode.com/posts',
      );
      expect(captured.headers['Content-Type'], contains('application/json'));
      final payload = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(payload['userId'], 'mahasiswa@kampus.ac.id');
      expect(payload['month'], '2026-12');
      expect(payload['balance'], 1000000);
      expect(sent.id, 101);
      expect(sent.balance, 1000000);
      service.dispose();
    });

    test('melempar ApiException saat status respons bukan 200/201', () async {
      final service = CurrencyApiService(
        client: MockClient((_) async => http.Response('gagal', 500)),
      );

      await expectLater(
        service.sendMonthlyReport(report),
        throwsA(
          isA<ApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            500,
          ),
        ),
      );
      service.dispose();
    });

    test('melempar ApiException saat pengiriman timeout', () async {
      final service = CurrencyApiService(
        timeout: const Duration(milliseconds: 10),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          return http.Response('{"id": 1}', 201);
        }),
      );

      await expectLater(
        service.sendMonthlyReport(report),
        throwsA(
          isA<ApiException>().having(
            (error) => error.isTimeout,
            'isTimeout',
            isTrue,
          ),
        ),
      );
      service.dispose();
    });

    test('menolak respons kosong atau bukan JSON object', () async {
      final responses = [
        http.Response('', 201),
        http.Response('[1, 2, 3]', 201),
      ];
      var index = 0;
      final service = CurrencyApiService(
        client: MockClient((_) async => responses[index++]),
      );

      for (var i = 0; i < responses.length; i++) {
        await expectLater(
          service.sendMonthlyReport(report),
          throwsA(isA<ApiException>()),
        );
      }
      service.dispose();
    });
  });
}
