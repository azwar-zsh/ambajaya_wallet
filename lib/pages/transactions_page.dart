import 'package:material_ui/material_ui.dart';

import '../models/category_model.dart';
import '../models/transaction_model.dart';
import '../storage/database_helper.dart';
import 'app_ui_helpers.dart';
import 'transaction_detail_page.dart';

/// Halaman daftar transaksi dengan filter per bulan dan filter jenis.
class TransactionsPage extends StatefulWidget {
  const TransactionsPage({
    super.key,
    required this.monthKey,
    required this.onPreviousMonth,
    required this.onNextMonth,
    this.refreshTick = 0,
    this.database,
    this.onEditTransaction,
    this.onDataChanged,
  });

  final String monthKey;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final int refreshTick;
  final DatabaseHelper? database;
  final Future<bool?> Function(TransactionModel transaction)? onEditTransaction;
  final VoidCallback? onDataChanged;

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  late final DatabaseHelper _db;
  bool _isLoading = true;
  String? _errorMessage;

  /// Null berarti tampilkan semua transaksi (pemasukan dan pengeluaran).
  String? _selectedType;
  Map<String, CategoryModel> _categories = {};
  List<TransactionModel> _transactions = [];

  @override
  void initState() {
    super.initState();
    _db = widget.database ?? DatabaseHelper.instance;
    _loadTransactions();
  }

  @override
  void didUpdateWidget(covariant TransactionsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.monthKey != widget.monthKey ||
        oldWidget.refreshTick != widget.refreshTick) {
      _loadTransactions();
    }
  }

  Future<void> _loadTransactions() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final List<CategoryModel> categories = await _db.getCategories();
      final List<TransactionModel> transactions = await _db.getTransactions(
        month: widget.monthKey,
        type: _selectedType,
      );

      final categoryMap = <String, CategoryModel>{};
      for (final category in categories) {
        categoryMap[category.id] = category;
      }

      if (!mounted) return;
      setState(() {
        _categories = categoryMap;
        _transactions = transactions;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat transaksi: $e';
        _isLoading = false;
      });
    }
  }

  void _changeTypeFilter(String? type) {
    if (_selectedType == type) return;
    setState(() => _selectedType = type);
    _loadTransactions();
  }

  Future<void> _openDetail(TransactionModel transaction) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TransactionDetailPage(
          transaction: transaction,
          category: _categories[transaction.categoryId],
          database: _db,
          onEdit: widget.onEditTransaction,
        ),
      ),
    );
    if (changed == true && mounted) {
      await _loadTransactions();
      widget.onDataChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Bulan sebelumnya',
                        onPressed: widget.onPreviousMonth,
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Text(
                          AppUiHelpers.formatMonthLabel(widget.monthKey),
                          style: textTheme.titleMedium,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Bulan berikutnya',
                        onPressed: widget.onNextMonth,
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Semua'),
                    selected: _selectedType == null,
                    onSelected: (_) => _changeTypeFilter(null),
                  ),
                  ChoiceChip(
                    label: const Text('Pengeluaran'),
                    selected: _selectedType == TransactionModel.typeExpense,
                    onSelected: (_) =>
                        _changeTypeFilter(TransactionModel.typeExpense),
                  ),
                  ChoiceChip(
                    label: const Text('Pemasukan'),
                    selected: _selectedType == TransactionModel.typeIncome,
                    onSelected: (_) =>
                        _changeTypeFilter(TransactionModel.typeIncome),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: _buildBody(colorScheme, textTheme),
        ),
      ],
    );
  }

  Widget _buildBody(ColorScheme colorScheme, TextTheme textTheme) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return RefreshIndicator(
        onRefresh: _loadTransactions,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            Icon(Icons.error_outline_rounded, size: 48, color: colorScheme.error),
            const SizedBox(height: 12),
            Text(_errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Center(
              child: FilledButton.icon(
                onPressed: _loadTransactions,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
              ),
            ),
          ],
        ),
      );
    }

    if (_transactions.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadTransactions,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 56,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              'Belum ada transaksi',
              style: textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Tekan tombol + untuk mencatat pemasukan atau pengeluaran baru.',
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadTransactions,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        itemCount: _transactions.length,
        separatorBuilder: (_, _) => const SizedBox(height: 6),
        itemBuilder: (context, index) {
          final tx = _transactions[index];
          final category = _categories[tx.categoryId];
          final isIncome = tx.isIncome;
          final amountColor =
              isIncome ? Colors.green.shade700 : colorScheme.error;
          final iconColor = category != null
              ? Color(category.colorValue)
              : colorScheme.primary;

          return Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              onTap: () => _openDetail(tx),
              leading: CircleAvatar(
                backgroundColor: iconColor.withValues(alpha: 0.14),
                child: Icon(
                  AppUiHelpers.categoryIcon(category?.iconKey ?? 'other'),
                  color: iconColor,
                  size: 20,
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      category?.name ?? 'Tanpa Kategori',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (tx.isPending) ...[
                    const SizedBox(width: 6),
                    Tooltip(
                      message: 'Menunggu sinkronisasi ke cloud',
                      child: Icon(
                        Icons.cloud_upload_rounded,
                        size: 15,
                        color: Colors.orange.shade800,
                      ),
                    ),
                  ],
                ],
              ),
              subtitle: Text(
                tx.note.trim().isEmpty
                    ? AppUiHelpers.formatShortDate(tx.date)
                    : '${AppUiHelpers.formatShortDate(tx.date)} • ${tx.note.trim()}',
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${isIncome ? '+' : '-'}${AppUiHelpers.formatCurrency(tx.amount)}',
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: amountColor,
                    ),
                  ),
                  if (tx.isForeignCurrency)
                    Text(
                      AppUiHelpers.formatCurrency(
                        tx.originalAmount!,
                        currency: tx.originalCurrency!,
                      ),
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}