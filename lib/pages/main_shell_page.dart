import 'package:material_ui/material_ui.dart';

import '../models/transaction_model.dart';
import '../storage/database_helper.dart';
import '../storage/prefs_service.dart';
import 'app_ui_helpers.dart';
import 'budgets_page.dart';
import 'currency_page.dart';
import 'settings_page.dart';
import 'summary_page.dart';
import 'transaction_form_page.dart';
import 'transactions_page.dart';

/// Kerangka navigasi utama dengan BottomNavigationBar untuk 4 halaman inti.
class MainShellPage extends StatefulWidget {
  const MainShellPage({
    super.key,
    required this.userEmail,
    required this.themeMode,
    required this.defaultCurrency,
    required this.onThemeModeChanged,
    required this.onDefaultCurrencyChanged,
    required this.onLogout,
    this.prefsService,
    this.database,
  });

  final String userEmail;
  final ThemeMode themeMode;
  final String defaultCurrency;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<String> onDefaultCurrencyChanged;
  final VoidCallback onLogout;
  final PrefsService? prefsService;
  final DatabaseHelper? database;

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  late final DatabaseHelper _db;
  int _selectedIndex = 0;
  int _refreshTick = 0;
  late String _monthKey;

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

  @override
  void initState() {
    super.initState();
    _db = widget.database ?? DatabaseHelper.instance;
    _monthKey = AppUiHelpers.currentMonthKey();
  }

  void _shiftMonth(int offset) {
    setState(() {
      _monthKey = AppUiHelpers.shiftMonthKey(_monthKey, offset);
    });
  }

  void _triggerRefresh() {
    setState(() => _refreshTick++);
  }

  Future<bool?> _openTransactionForm({TransactionModel? existing}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TransactionFormPage(
          existingTransaction: existing,
          initialMonthKey: _monthKey,
          database: _db,
        ),
      ),
    );
    if (saved == true && mounted) {
      _triggerRefresh();
    }
    return saved;
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(
          userEmail: widget.userEmail,
          themeMode: widget.themeMode,
          defaultCurrency: widget.defaultCurrency,
          prefsService: widget.prefsService,
          database: _db,
          onThemeModeChanged: widget.onThemeModeChanged,
          onDefaultCurrencyChanged: widget.onDefaultCurrencyChanged,
          onDataChanged: _triggerRefresh,
          onLogout: widget.onLogout,
        ),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: Text(
          'Sesi untuk ${widget.userEmail} akan ditutup. '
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
      widget.onLogout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      SummaryPage(
        monthKey: _monthKey,
        refreshTick: _refreshTick,
        database: _db,
        onPreviousMonth: () => _shiftMonth(-1),
        onNextMonth: () => _shiftMonth(1),
        onViewAllTransactions: () => setState(() => _selectedIndex = 1),
        onOpenBudgets: () => setState(() => _selectedIndex = 2),
        onEditTransaction: (tx) => _openTransactionForm(existing: tx),
        onDataChanged: _triggerRefresh,
      ),
      TransactionsPage(
        monthKey: _monthKey,
        refreshTick: _refreshTick,
        database: _db,
        onPreviousMonth: () => _shiftMonth(-1),
        onNextMonth: () => _shiftMonth(1),
        onEditTransaction: (tx) => _openTransactionForm(existing: tx),
        onDataChanged: _triggerRefresh,
      ),
      BudgetsPage(
        monthKey: _monthKey,
        refreshTick: _refreshTick,
        database: _db,
        onPreviousMonth: () => _shiftMonth(-1),
        onNextMonth: () => _shiftMonth(1),
        onDataChanged: _triggerRefresh,
      ),
      CurrencyPage(
        defaultCurrency: widget.defaultCurrency,
        prefsService: widget.prefsService,
      ),
    ];

    final showAddFab = _selectedIndex == 0 || _selectedIndex == 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        actions: [
          IconButton(
            tooltip: 'Pengaturan',
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_rounded),
          ),
          IconButton(
            tooltip: 'Keluar (${widget.userEmail})',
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