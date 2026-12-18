import 'package:flutter_test/flutter_test.dart';

import 'package:ambajaya_wallet/models/budget_model.dart';
import 'package:ambajaya_wallet/models/currency_rates.dart';
import 'package:ambajaya_wallet/models/monthly_report.dart';
import 'package:ambajaya_wallet/models/transaction_model.dart';
import 'package:ambajaya_wallet/pages/app_ui_helpers.dart';

void main() {
  group('CurrencyRates', () {
    test('fromJson mem-parsing base code, waktu pembaruan, dan kurs', () {
      final rates = CurrencyRates.fromJson({
        'result': 'success',
        'base_code': 'idr',
        'time_last_update_utc': 'Fri, 18 Dec 2026 00:00:00 +0000',
        'rates': {'IDR': 1, 'USD': 0.000062, 'SGD': 0.000084},
      });

      expect(rates.baseCode, 'IDR');
      expect(rates.lastUpdateUtc, 'Fri, 18 Dec 2026 00:00:00 +0000');
      expect(rates.rates['USD'], 0.000062);
      expect(rates.rates['SGD'], 0.000084);
    });

    test('fromJson menolak payload yang tidak valid', () {
      expect(
        () => CurrencyRates.fromJson({
          'base_code': '',
          'rates': {'USD': 1},
        }),
        throwsFormatException,
      );
      expect(
        () => CurrencyRates.fromJson({'base_code': 'IDR', 'rates': {}}),
        throwsFormatException,
      );
      expect(
        () => CurrencyRates.fromJson({
          'base_code': 'IDR',
          'rates': {'USD': null},
        }),
        throwsFormatException,
      );
      expect(
        () => CurrencyRates.fromJson({'base_code': 'IDR', 'rates': 'salah'}),
        throwsFormatException,
      );
    });

    test(
      'convertToBase dan convertFromBase mengonversi nilai dengan benar',
      () {
        const rates = CurrencyRates(
          baseCode: 'IDR',
          lastUpdateUtc: 'now',
          rates: {'IDR': 1, 'USD': 0.000062, 'SGD': 0.000084},
        );

        expect(rates.convertToBase(62, 'USD'), closeTo(1000000, 0.01));
        expect(rates.convertFromBase(1000000, 'USD'), closeTo(62, 0.0001));
        expect(rates.convertToBase(500000, 'IDR'), 500000);
        expect(rates.convertFromBase(500000, 'IDR'), 500000);
        expect(rates.convertToBase(1, 'EUR'), isNull);
        expect(rates.convertFromBase(1, 'EUR'), isNull);
      },
    );

    test('toJson dapat dibaca ulang oleh fromJson tanpa kehilangan data', () {
      const original = CurrencyRates(
        baseCode: 'IDR',
        lastUpdateUtc: 'Fri, 18 Dec 2026 00:00:00 +0000',
        rates: {'IDR': 1, 'USD': 0.000062},
      );

      final restored = CurrencyRates.fromJson(original.toJson());

      expect(restored.baseCode, original.baseCode);
      expect(restored.lastUpdateUtc, original.lastUpdateUtc);
      expect(restored.rates, original.rates);
    });
  });

  group('MonthlyReport', () {
    test(
      'menghitung saldo dan menyertakan field opsional saat serialisasi',
      () {
        const report = MonthlyReport(
          id: 7,
          userId: 'mahasiswa@kampus.ac.id',
          month: '2026-12',
          totalIncome: 1500000,
          totalExpense: 500000,
          currency: 'IDR',
          note: 'Catatan bulanan',
        );

        expect(report.balance, 1000000);
        final json = report.toJson();
        expect(json['id'], 7);
        expect(json['userId'], 'mahasiswa@kampus.ac.id');
        expect(json['balance'], 1000000);
        expect(json['note'], 'Catatan bulanan');
      },
    );

    test('fromJson menangani id string serta default nilai yang hilang', () {
      final parsed = MonthlyReport.fromJson({
        'id': '42',
        'userId': 123,
        'totalIncome': 1000000,
        'totalExpense': 250000,
      });

      expect(parsed.id, 42);
      expect(parsed.userId, '123');
      expect(parsed.currency, 'IDR');
      expect(parsed.month, '');
      expect(parsed.balance, 750000);
      expect(parsed.note, isNull);
    });

    test('toJson tidak menambahkan note kosong atau id null', () {
      const report = MonthlyReport(
        userId: 'user',
        month: '2026-12',
        totalIncome: 100,
        totalExpense: 40,
        currency: 'USD',
      );

      final json = report.toJson();
      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('note'), isFalse);
      expect(json['balance'], 60);
    });
  });

  group('TransactionModel dan BudgetModel', () {
    test('TransactionModel mempertahankan data saat round-trip map', () {
      final transaction = TransactionModel(
        id: 'tx-1',
        amount: 1000000,
        categoryId: 'cat-makan',
        type: TransactionModel.typeIncome,
        date: DateTime(2026, 12, 18),
        note: 'Uang saku',
        originalAmount: 62,
        originalCurrency: 'USD',
        updatedAt: DateTime(2026, 12, 18, 10),
      );

      final map = transaction.toMap();
      final restored = TransactionModel.fromMap(map);

      expect(transaction.monthKey, '2026-12');
      expect(transaction.isIncome, isTrue);
      expect(transaction.isForeignCurrency, isTrue);
      expect(restored.id, transaction.id);
      expect(restored.amount, transaction.amount);
      expect(restored.originalCurrency, 'USD');
      expect(restored.note, 'Uang saku');
      expect(restored.date, transaction.date);
    });

    test('TransactionModel.copyWith dapat menghapus mata uang asli', () {
      final transaction = TransactionModel(
        id: 'tx-1',
        amount: 1000,
        categoryId: 'cat-makan',
        type: TransactionModel.typeExpense,
        date: DateTime(2026, 12, 18),
        originalAmount: 0.07,
        originalCurrency: 'USD',
        updatedAt: DateTime(2026, 12, 18),
      );

      final cleared = transaction.copyWith(clearOriginalCurrency: true);
      expect(cleared.originalAmount, isNull);
      expect(cleared.originalCurrency, isNull);
      expect(cleared.isForeignCurrency, isFalse);
    });

    test('BudgetModel round-trip map dan status sinkronisasi', () {
      final budget = BudgetModel(
        id: 'budget-1',
        categoryId: 'cat-makan',
        month: '2026-12',
        limitAmount: 750000,
        updatedAt: DateTime(2026, 12, 18),
      );

      expect(budget.isPending, isTrue);
      expect(budget.isSynced, isFalse);

      final restored = BudgetModel.fromMap(budget.toMap());
      expect(restored.id, 'budget-1');
      expect(restored.categoryId, 'cat-makan');
      expect(restored.month, '2026-12');
      expect(restored.limitAmount, 750000);

      final synced = restored.copyWith(syncStatus: BudgetModel.statusSynced);
      expect(synced.isSynced, isTrue);
      expect(synced.isPending, isFalse);
    });
  });

  group('AppUiHelpers', () {
    test('formatCurrency memformat Rupiah dan mata uang asing', () {
      expect(AppUiHelpers.formatCurrency(1000000), 'Rp1.000.000');
      expect(AppUiHelpers.formatCurrency(-12500), '-Rp12.500');
      expect(AppUiHelpers.formatCurrency(62.5, currency: 'usd'), '62,50 USD');
    });

    test('shiftMonthKey dan formatMonthLabel menangani batas tahun', () {
      expect(AppUiHelpers.shiftMonthKey('2026-12', 1), '2027-01');
      expect(AppUiHelpers.shiftMonthKey('2026-01', -1), '2025-12');
      expect(AppUiHelpers.formatMonthLabel('2026-12'), 'Desember 2026');
      expect(AppUiHelpers.formatMonthLabel('bukan-bulan'), 'bukan-bulan');
    });
  });
}
