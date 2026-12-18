import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category_model.dart';
import '../models/transaction_model.dart';
import '../state/budget_state.dart';
import '../state/transaction_state.dart';
import 'app_ui_helpers.dart';

/// Halaman detail transaksi yang menerima object [TransactionModel] via Navigator.push.
class TransactionDetailPage extends StatefulWidget {
  const TransactionDetailPage({
    super.key,
    required this.transaction,
    this.category,
    this.onEdit,
  });

  final TransactionModel transaction;
  final CategoryModel? category;
  final Future<bool?> Function(TransactionModel transaction)? onEdit;

  @override
  State<TransactionDetailPage> createState() => _TransactionDetailPageState();
}

class _TransactionDetailPageState extends State<TransactionDetailPage> {
  late TransactionModel _transaction;
  CategoryModel? _category;
  bool _hasChanged = false;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _transaction = widget.transaction;
    _category = widget.category;
    if (_category == null) {
      _loadCategory();
    }
  }

  Future<void> _loadCategory() async {
    final loaded = await context
        .read<TransactionState>()
        .fetchCategoryById(_transaction.categoryId);
    if (!mounted) return;
    setState(() => _category = loaded);
  }

  Future<void> _reloadTransaction() async {
    final transactionState = context.read<TransactionState>();
    final latest = await transactionState.fetchTransactionById(_transaction.id);
    if (!mounted) return;
    if (latest == null) {
      Navigator.of(context).pop(true);
      return;
    }
    final latestCategory =
        transactionState.categoryById(latest.categoryId) ??
        await transactionState.fetchCategoryById(latest.categoryId);
    if (!mounted) return;
    setState(() {
      _transaction = latest;
      _category = latestCategory;
      _hasChanged = true;
    });
  }

  Future<void> _handleEdit() async {
    if (widget.onEdit == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Form edit transaksi disambungkan pada Tahap 3C.'),
        ),
      );
      return;
    }

    setState(() => _isBusy = true);
    final updated = await widget.onEdit!(_transaction);
    if (!mounted) return;
    setState(() => _isBusy = false);

    if (updated == true) {
      await _reloadTransaction();
    }
  }

  Future<void> _handleDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Transaksi?'),
        content: Text(
          'Transaksi sebesar ${AppUiHelpers.formatCurrency(_transaction.amount)} '
          'akan dihapus dari penyimpanan lokal.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final transactionState = context.read<TransactionState>();
    final budgetState = context.read<BudgetState>();
    setState(() => _isBusy = true);
    try {
      await transactionState.deleteTransaction(_transaction.id);
      await budgetState.load();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transaksi berhasil dihapus.')),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghapus transaksi: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  String _formatDateTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${AppUiHelpers.formatShortDate(dt)}, $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isIncome = _transaction.isIncome;
    final amountColor = isIncome ? Colors.green.shade700 : colorScheme.error;
    final categoryName = _category?.name ?? 'Tanpa Kategori';
    final categoryColor = _category != null
        ? Color(_category!.colorValue)
        : colorScheme.primary;

    return PopScope(
      canPop: !_hasChanged,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.of(context).pop(true);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Detail Transaksi')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: categoryColor.withValues(alpha: 0.16),
                          child: Icon(
                            AppUiHelpers.categoryIcon(
                              _category?.iconKey ?? 'other',
                            ),
                            size: 28,
                            color: categoryColor,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          categoryName,
                          style: textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${isIncome ? '+' : '-'}'
                          '${AppUiHelpers.formatCurrency(_transaction.amount)}',
                          style: textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: amountColor,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (_transaction.isForeignCurrency) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Nominal asal: ${AppUiHelpers.formatCurrency(_transaction.originalAmount!, currency: _transaction.originalCurrency!)}',
                            style: textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            Chip(
                              avatar: Icon(
                                isIncome
                                    ? Icons.arrow_downward_rounded
                                    : Icons.arrow_upward_rounded,
                                size: 16,
                                color: amountColor,
                              ),
                              label: Text(isIncome ? 'Pemasukan' : 'Pengeluaran'),
                            ),
                            Chip(
                              avatar: Icon(
                                _transaction.isPending
                                    ? Icons.cloud_upload_rounded
                                    : Icons.cloud_done_rounded,
                                size: 16,
                                color: _transaction.isPending
                                    ? Colors.orange.shade800
                                    : Colors.green.shade700,
                              ),
                              label: Text(
                                _transaction.isPending
                                    ? 'Menunggu Sync'
                                    : 'Tersinkron',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Informasi Transaksi', style: textTheme.titleMedium),
                        const SizedBox(height: 12),
                        _DetailRow(
                          icon: Icons.calendar_today_rounded,
                          label: 'Tanggal',
                          value: AppUiHelpers.formatShortDate(_transaction.date),
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          icon: Icons.notes_rounded,
                          label: 'Catatan',
                          value: _transaction.note.trim().isEmpty
                              ? '-'
                              : _transaction.note.trim(),
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          icon: Icons.update_rounded,
                          label: 'Diperbarui',
                          value: _formatDateTime(_transaction.updatedAt),
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          icon: Icons.fingerprint_rounded,
                          label: 'ID Transaksi (UUID)',
                          value: _transaction.id,
                          selectable: true,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: _isBusy ? null : _handleEdit,
                        icon: const Icon(Icons.edit_rounded),
                        label: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isBusy ? null : _handleDelete,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colorScheme.error,
                          side: BorderSide(color: colorScheme.error),
                        ),
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Hapus'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.selectable = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              selectable
                  ? SelectableText(value, style: textTheme.bodyMedium)
                  : Text(value, style: textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}