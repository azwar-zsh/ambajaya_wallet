import 'package:flutter_test/flutter_test.dart';

import 'package:ambajaya_wallet/models/budget_model.dart';
import 'package:ambajaya_wallet/models/category_model.dart';
import 'package:ambajaya_wallet/models/transaction_model.dart';
import 'package:ambajaya_wallet/state/budget_state.dart';
import 'package:ambajaya_wallet/state/transaction_state.dart';

import '../helpers/fakes.dart';

void main() {
  group('TransactionState', () {
    test(
      'load mengisi kategori, total bulanan, transaksi terbaru, dan antrean',
      () async {
        final fakeDb = FakeDatabaseHelper();
        final state = TransactionState(
          database: fakeDb,
          initialMonthKey: testMonthKey,
        );

        await state.load();

        expect(state.isLoading, isFalse);
        expect(state.errorMessage, isNull);
        expect(state.monthKey, testMonthKey);
        expect(state.categories, hasLength(3));
        expect(state.categoryById('cat-makan')?.name, 'Makan & Minum');
        expect(state.transactions.map((item) => item.id), ['tx-2', 'tx-1']);
        expect(state.totalIncome, 1500000);
        expect(state.totalExpense, 500000);
        expect(state.balance, 1000000);
        expect(state.expenseByCategory['cat-makan'], 500000);
        expect(state.pendingSyncCount, 2);
      },
    );

    test(
      'setTypeFilter menyaring transaksi tanpa memuat ulang database',
      () async {
        final fakeDb = FakeDatabaseHelper();
        final state = TransactionState(
          database: fakeDb,
          initialMonthKey: testMonthKey,
        );
        await state.load();
        var notifications = 0;
        state.addListener(() => notifications++);

        state.setTypeFilter(TransactionModel.typeIncome);
        expect(state.selectedType, TransactionModel.typeIncome);
        expect(state.transactions.map((item) => item.id), ['tx-1']);

        state.setTypeFilter(TransactionModel.typeExpense);
        expect(state.transactions.map((item) => item.id), ['tx-2']);

        state.setTypeFilter(TransactionModel.typeExpense);
        expect(notifications, 2);

        state.setTypeFilter(null);
        expect(state.transactions, hasLength(2));
        expect(notifications, 3);
      },
    );

    test(
      'addTransaction dan deleteTransaction memuat ulang ringkasan',
      () async {
        final fakeDb = FakeDatabaseHelper();
        final state = TransactionState(
          database: fakeDb,
          initialMonthKey: testMonthKey,
        );
        await state.load();

        await state.addTransaction(
          TransactionModel(
            id: 'tx-3',
            amount: 250000,
            categoryId: 'cat-uang-saku',
            type: TransactionModel.typeIncome,
            date: DateTime(2026, 12, 20),
            updatedAt: DateTime(2026, 12, 20),
          ),
        );
        expect(state.totalIncome, 1750000);
        expect(state.balance, 1250000);
        expect(state.transactions.first.id, 'tx-3');

        await state.deleteTransaction('tx-3');
        expect(state.totalIncome, 1500000);
        expect(state.balance, 1000000);
        expect(state.transactions, hasLength(2));
      },
    );

    test(
      'load menangkap error dan pulih saat database kembali tersedia',
      () async {
        final fakeDb = FakeDatabaseHelper(failReads: true);
        final state = TransactionState(
          database: fakeDb,
          initialMonthKey: testMonthKey,
        );

        await state.load();
        expect(state.isLoading, isFalse);
        expect(state.errorMessage, contains('Gagal memuat data keuangan'));

        fakeDb.failReads = false;
        await state.load();
        expect(state.errorMessage, isNull);
        expect(state.balance, 1000000);
      },
    );
  });

  group('BudgetState dan BudgetProgressItem', () {
    test(
      'load menghitung realisasi, total, dan kategori yang terlampaui',
      () async {
        final updatedAt = DateTime(2026, 12, 18);
        final fakeDb = FakeDatabaseHelper(
          transactions: [
            TransactionModel(
              id: 'tx-income',
              amount: 1500000,
              categoryId: 'cat-uang-saku',
              type: TransactionModel.typeIncome,
              date: DateTime(2026, 12, 1),
              updatedAt: updatedAt,
            ),
            TransactionModel(
              id: 'tx-makan',
              amount: 800000,
              categoryId: 'cat-makan',
              type: TransactionModel.typeExpense,
              date: DateTime(2026, 12, 5),
              updatedAt: updatedAt,
            ),
            TransactionModel(
              id: 'tx-transport',
              amount: 200000,
              categoryId: 'cat-transport',
              type: TransactionModel.typeExpense,
              date: DateTime(2026, 12, 6),
              updatedAt: updatedAt,
            ),
          ],
          budgets: [
            BudgetModel(
              id: 'budget-makan',
              categoryId: 'cat-makan',
              month: testMonthKey,
              limitAmount: 750000,
              updatedAt: updatedAt,
            ),
            BudgetModel(
              id: 'budget-transport',
              categoryId: 'cat-transport',
              month: testMonthKey,
              limitAmount: 300000,
              updatedAt: updatedAt,
            ),
          ],
        );
        final state = BudgetState(
          database: fakeDb,
          initialMonthKey: testMonthKey,
        );

        await state.load();

        expect(state.isLoading, isFalse);
        expect(state.errorMessage, isNull);
        expect(state.items, hasLength(2));
        expect(state.items.first.budget.categoryId, 'cat-makan');
        expect(state.items.first.spent, 800000);
        expect(state.items.first.isOver, isTrue);
        expect(state.items.first.remaining, -50000);
        expect(state.items.last.isOver, isFalse);
        expect(state.totalLimit, 1050000);
        expect(state.totalSpent, 1000000);
        expect(state.overBudgetCount, 1);
      },
    );

    test(
      'BudgetProgressItem menandai kategori hampir habis pada rasio 80 persen',
      () {
        final budget = BudgetModel(
          id: 'budget-1',
          categoryId: 'cat-makan',
          month: testMonthKey,
          limitAmount: 1000,
          updatedAt: DateTime(2026, 12, 18),
        );
        final item = BudgetProgressItem(
          budget: budget,
          category: const CategoryModel(
            id: 'cat-makan',
            name: 'Makan & Minum',
            type: CategoryModel.typeExpense,
            iconKey: 'food',
            colorValue: 0xFFE53935,
          ),
          spent: 800,
        );

        expect(item.ratio, closeTo(0.8, 0.0001));
        expect(item.remaining, 200);
        expect(item.isNear, isTrue);
        expect(item.isOver, isFalse);
      },
    );

    test('saveBudget dan deleteBudget memuat ulang item anggaran', () async {
      final fakeDb = FakeDatabaseHelper();
      final state = BudgetState(
        database: fakeDb,
        initialMonthKey: testMonthKey,
      );
      await state.load();

      await state.saveBudget(
        BudgetModel(
          id: 'budget-2',
          categoryId: 'cat-transport',
          month: testMonthKey,
          limitAmount: 300000,
          updatedAt: DateTime(2026, 12, 18),
        ),
      );
      expect(state.items, hasLength(2));
      expect(state.totalLimit, 1050000);

      await state.deleteBudget('budget-2');
      expect(state.items, hasLength(1));
      expect(state.totalLimit, 750000);
    });

    test('load menangkap error dan pulih setelah database tersedia', () async {
      final fakeDb = FakeDatabaseHelper(failReads: true);
      final state = BudgetState(
        database: fakeDb,
        initialMonthKey: testMonthKey,
      );

      await state.load();
      expect(state.isLoading, isFalse);
      expect(state.errorMessage, contains('Gagal memuat anggaran'));

      fakeDb.failReads = false;
      await state.load();
      expect(state.errorMessage, isNull);
      expect(state.items, hasLength(1));
    });
  });
}
