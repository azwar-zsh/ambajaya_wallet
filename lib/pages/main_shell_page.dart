import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/transaction_model.dart';
import '../state/auth_state.dart';
import '../state/budget_state.dart';
import '../state/transaction_state.dart';
import 'app_ui_helpers.dart';
import 'budgets_page.dart';
import 'currency_page.dart';
import 'settings_page.dart';
import 'summary_page.dart';
import 'transaction_form_page.dart';
import 'transactions_page.dart';

/// Kerangka navigasi utama dengan BottomNavigationBar untuk 4 halaman inti.
///
/// State keuangan (bulan aktif, transaksi, anggaran) dibaca dari Provider
/// sehingga tidak lagi dioper lewat callback atau refreshTick.
class MainShellPage extends StatefulWidget {
  const MainShellPage({super.key});

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  int _selectedIndex = 0;

  static const List<String> _titles = [
    'Ringkasan',
    'Daftar Transaksi',
    'Anggaran Bulanan',
    'Kurs Mata Uang',
  ];

  static const List<BottomNavigationBarItem> _navItems = [
    BottomNavigationBarItem(
      icon: Icon(Icons.dashboard_rounded),
      label: 'Ringkasan',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.receipt_long_rounded),
      label: 'Transaksi',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.pie_chart_rounded),
      label: 'Anggaran',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.currency_exchange_rounded),
      label: 'Kurs',
    ),
  ];

  void _shiftMonth(int offset) {
    final transactionState = context.read<TransactionState>();
    final nextMonth = AppUiHelpers.shiftMonthKey(
      transactionState.monthKey,
      offset,
    );
    transactionState.setMonth(nextMonth);
    context.read<BudgetState>().setMonth(nextMonth);
  }

  Future<bool?> _openTransactionForm({TransactionModel? existing}) async {
    final monthKey = context.read<TransactionState>().monthKey;
    return Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TransactionFormPage(
          existingTransaction: existing,
          initialMonthKey: monthKey,
        ),
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
    );
  }

  Future<void> _confirmLogout() async {
    final userEmail = context.read<AuthState>().userEmail ?? '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: Text(
          'Sesi untuk $userEmail akan ditutup. '
          'Data lokal di perangkat tetap tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      context.read<AuthState>().signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    // select: hanya bagian yang membutuhkan email dan bulan aktif yang rebuild.
    final userEmail = context.select<AuthState, String>(
      (auth) => auth.userEmail ?? '',
    );
    final monthKey = context.select<TransactionState, String>(
      (state) => state.monthKey,
    );

    final pages = <Widget>[
      SummaryPage(
        monthKey: monthKey,
        onPreviousMonth: () => _shiftMonth(-1),
        onNextMonth: () => _shiftMonth(1),
        onViewAllTransactions: () => setState(() => _selectedIndex = 1),
        onOpenBudgets: () => setState(() => _selectedIndex = 2),
        onEditTransaction: (transaction) =>
            _openTransactionForm(existing: transaction),
      ),
      TransactionsPage(
        monthKey: monthKey,
        onPreviousMonth: () => _shiftMonth(-1),
        onNextMonth: () => _shiftMonth(1),
        onEditTransaction: (transaction) =>
            _openTransactionForm(existing: transaction),
      ),
      BudgetsPage(
        onPreviousMonth: () => _shiftMonth(-1),
        onNextMonth: () => _shiftMonth(1),
      ),
      const CurrencyPage(),
    ];

    final showAddFab = _selectedIndex == 0 || _selectedIndex == 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        actions: [
          // Selector: badge antrean sync hanya rebuild saat jumlahnya berubah.
          Selector<TransactionState, int>(
            selector: (_, state) => state.pendingSyncCount,
            builder: (context, pendingCount, _) {
              if (pendingCount <= 0) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Tooltip(
                  message: '$pendingCount data menunggu sinkronisasi',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.cloud_upload_rounded,
                        size: 18,
                        color: Colors.orange.shade800,
                      ),
                      const SizedBox(width: 4),
                      Text('$pendingCount'),
                    ],
                  ),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Pengaturan',
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_rounded),
          ),
          IconButton(
            tooltip: 'Keluar ($userEmail)',
            onPressed: _confirmLogout,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: pages[_selectedIndex],
      floatingActionButton: showAddFab
          ? FloatingActionButton.extended(
              onPressed: () => _openTransactionForm(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Transaksi'),
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        type: BottomNavigationBarType.fixed,
        items: _navItems,
        onTap: (index) {
          setState(() => _selectedIndex = index);
        },
      ),
    );
  }
}
