import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/transaction_model.dart';
import '../state/transaction_state.dart';
import 'app_ui_helpers.dart';
import 'transaction_detail_page.dart';

/// Halaman daftar transaksi dengan filter per bulan dan filter jenis.
///
/// Daftar transaksi dan filter jenis dibaca dari [TransactionState] sehingga
/// perubahan filter atau data langsung memperbarui tampilan.
class TransactionsPage extends StatelessWidget {
  const TransactionsPage({
    super.key,
    required this.monthKey,
    required this.onPreviousMonth,
    required this.onNextMonth,
    this.onEditTransaction,
  });

  final String monthKey;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final Future<bool?> Function(TransactionModel transaction)? onEditTransaction;

  Future<void> _openDetail(
    BuildContext context,
    TransactionModel transaction,
  ) async {
    final finance = context.read<TransactionState>();
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TransactionDetailPage(
          transaction: transaction,
          category: finance.categoryById(transaction.categoryId),
          onEdit: onEditTransaction,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    // watch: halaman transaksi bereaksi pada perubahan daftar/filter/status.
    final finance = context.watch<TransactionState>();
    final selectedType = finance.selectedType;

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
                        onPressed: onPreviousMonth,
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Text(
                          AppUiHelpers.formatMonthLabel(monthKey),
                          style: textTheme.titleMedium,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Bulan berikutnya',
                        onPressed: onNextMonth,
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
                    selected: selectedType == null,
                    onSelected: (_) =>
                        context.read<TransactionState>().setTypeFilter(null),
                  ),
                  ChoiceChip(
                    label: const Text('Pengeluaran'),
                    selected: selectedType == TransactionModel.typeExpense,
                    onSelected: (_) => context
                        .read<TransactionState>()
                        .setTypeFilter(TransactionModel.typeExpense),
                  ),
                  ChoiceChip(
                    label: const Text('Pemasukan'),
                    selected: selectedType == TransactionModel.typeIncome,
                    onSelected: (_) => context
                        .read<TransactionState>()
                        .setTypeFilter(TransactionModel.typeIncome),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: _buildBody(context, finance, colorScheme, textTheme),
        ),
      ],
    );
  }

  Widget _buildBody(
    BuildContext context,
    TransactionState finance,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    Future<void> reload() => context.read<TransactionState>().load();

    if (finance.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (finance.errorMessage != null) {
      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(finance.errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Center(
              child: FilledButton.icon(
                onPressed: reload,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
              ),
            ),
          ],
        ),
      );
    }

    final transactions = finance.transactions;
    if (transactions.isEmpty) {
      return RefreshIndicator(
        onRefresh: reload,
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

    final categoryMap = finance.categoryMap;

    return RefreshIndicator(
      onRefresh: reload,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        itemCount: transactions.length,
        separatorBuilder: (_, _) => const SizedBox(height: 6),
        itemBuilder: (context, index) {
          final tx = transactions[index];
          final category = categoryMap[tx.categoryId];
          final isIncome = tx.isIncome;
          final amountColor =
              isIncome ? Colors.green.shade700 : colorScheme.error;
          final iconColor = category != null
              ? Color(category.colorValue)
              : colorScheme.primary;

          return Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              onTap: () => _openDetail(context, tx),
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
                    : '${AppUiHelpers.formatShortDate(tx.date)} • '
                          '${tx.note.trim()}',
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${isIncome ? '+' : '-'}'
                    '${AppUiHelpers.formatCurrency(tx.amount)}',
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
