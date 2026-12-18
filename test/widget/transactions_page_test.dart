import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:ambajaya_wallet/pages/app_ui_helpers.dart';
import 'package:ambajaya_wallet/pages/transactions_page.dart';
import 'package:ambajaya_wallet/state/transaction_state.dart';

import '../helpers/fakes.dart';

void main() {
  testWidgets('TransactionsPage memfilter daftar lewat ChoiceChip', (
    WidgetTester tester,
  ) async {
    final monthKey = AppUiHelpers.currentMonthKey();
    final state = TransactionState(
      database: FakeDatabaseHelper(monthKey: monthKey),
      initialMonthKey: monthKey,
    );
    await state.load();

    await tester.pumpWidget(
      ChangeNotifierProvider<TransactionState>.value(
        value: state,
        child: MaterialApp(
          theme: AppUiHelpers.buildLightTheme(),
          home: Scaffold(
            body: TransactionsPage(
              monthKey: monthKey,
              onPreviousMonth: () {},
              onNextMonth: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Uang Saku'), findsOneWidget);
    expect(find.text('Makan & Minum'), findsOneWidget);

    await tester.tap(find.text('Pemasukan'));
    await tester.pumpAndSettle();

    expect(state.selectedType, 'income');
    expect(find.text('Uang Saku'), findsOneWidget);
    expect(find.text('Makan & Minum'), findsNothing);

    await tester.tap(find.text('Pengeluaran'));
    await tester.pumpAndSettle();

    expect(state.selectedType, 'expense');
    expect(find.text('Uang Saku'), findsNothing);
    expect(find.text('Makan & Minum'), findsOneWidget);
  });
}
