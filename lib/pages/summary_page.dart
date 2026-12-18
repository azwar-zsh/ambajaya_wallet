import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category_model.dart';
import '../models/transaction_model.dart';
import '../state/budget_state.dart';
import '../state/transaction_state.dart';
import 'app_ui_helpers.dart';
import 'transaction_detail_page.dart';

/// Halaman Ringkasan saldo, pengeluaran per kategori, dan peringatan anggaran.
///
/// Seluruh data reaktif dibaca dari [TransactionState] (Consumer) dan
/// [BudgetState] (select) sehingga perubahan transaksi/anggaran langsung
/// tercermin tanpa refresh manual.
class SummaryPage extends StatelessWidget {
  const SummaryPage({
    super.key,
    required this.monthKey,
    required this.onPreviousMonth,
    required this.onNextMonth,
    this.onViewAllTransactions,
    this.onOpenBudgets,
    this.onEditTransaction,
  });

  final String monthKey;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback? onViewAllTransactions;
  final VoidCallback? onOpenBudgets;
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

    return Consumer<TransactionState>(
      builder: (context, finance, _) {
        // select: ringkasan hanya ikut rebuild saat daftar progres anggaran
        // berubah, bukan setiap kali state lain di BudgetState berubah.
        final budgetItems = context
            .select<BudgetState, List<BudgetProgressItem>>(
              (budgets) => budgets.items,
            );

        if (finance.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (finance.errorMessage != null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 48,
                    color: colorScheme.error,
                  ),
                  const SizedBox(height: 12),
                  Text(finance.errorMessage!, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => context.read<TransactionState>().load(),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba Lagi'),
                  ),
                ],
              ),
            ),
          );
        }

        final categoryMap = finance.categoryMap;
        final budgetLimitByCategory = <String, double>{};
        final overBudgetNames = <String>[];
        for (final item in budgetItems) {
          budgetLimitByCategory[item.budget.categoryId] = item.limit;
          if (item.isOver) {
            overBudgetNames.add(item.category?.name ?? 'Kategori');
          }
        }

        final expenseBreakdown = <_CategoryExpenseItem>[];
        finance.expenseByCategory.forEach((categoryId, total) {
          if (total > 0) {
            expenseBreakdown.add(
              _CategoryExpenseItem(
                categoryId: categoryId,
                category: categoryMap[categoryId],
                total: total,
                budgetLimit: budgetLimitByCategory[categoryId],
              ),
            );
          }
        });
        expenseBreakdown.sort((a, b) => b.total.compareTo(a.total));

        final recentTransactions = finance.recentTransactions;
        final expense = finance.totalExpense;

        return RefreshIndicator(
          onRefresh: () => context.read<TransactionState>().load(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              _MonthSelectorBar(
                monthKey: monthKey,
                onPreviousMonth: onPreviousMonth,
                onNextMonth: onNextMonth,
              ),
              const SizedBox(height: 12),
              Card(
                color: colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Saldo Bulan Ini',
                        style: textTheme.labelLarge?.copyWith(
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppUiHelpers.formatCurrency(finance.balance),
                        style: textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _TotalTile(
                              icon: Icons.arrow_downward_rounded,
                              label: 'Pemasukan',
                              amount: AppUiHelpers.formatCurrency(
                                finance.totalIncome,
                              ),
                              color: Colors.green.shade800,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _TotalTile(
                              icon: Icons.arrow_upward_rounded,
                              label: 'Pengeluaran',
                              amount: AppUiHelpers.formatCurrency(expense),
                              color: colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                      if (finance.pendingSyncCount > 0) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(
                              Icons.cloud_upload_rounded,
                              size: 16,
                              color: colorScheme.onPrimaryContainer,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${finance.pendingSyncCount} data menunggu '
                                'sinkronisasi (offline)',
                                style: textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (overBudgetNames.isNotEmpty) ...[
                const SizedBox(height: 12),
                Card(
                  color: colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: colorScheme.onErrorContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Anggaran Terlampaui',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: colorScheme.onErrorContainer,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Kategori: ${overBudgetNames.join(', ')}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onErrorContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (onOpenBudgets != null)
                          TextButton(
                            onPressed: onOpenBudgets,
                            style: TextButton.styleFrom(
                              foregroundColor: colorScheme.onErrorContainer,
                            ),
                            child: const Text('Lihat'),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Text('Pengeluaran per Kategori', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              if (expenseBreakdown.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Icon(
                          Icons.pie_chart_outline_rounded,
                          size: 36,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Belum ada pengeluaran pada bulan ini.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: expenseBreakdown.map((item) {
                        final share = expense > 0 ? (item.total / expense) : 0.0;
                        final limit = item.budgetLimit;
                        final isOver = limit != null && item.total > limit;
                        final barColor = isOver
                            ? colorScheme.error
                            : Color(
                                item.category?.colorValue ??
                                    colorScheme.primary.toARGB32(),
                              );

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    AppUiHelpers.categoryIcon(
                                      item.category?.iconKey ?? 'other',
                                    ),
                                    size: 20,
                                    color: barColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      item.category?.name ?? 'Tanpa Kategori',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${(share * 100).toStringAsFixed(0)}%',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppUiHelpers.formatCurrency(item.total),
                                    style: textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              LinearProgressIndicator(
                                value: share.clamp(0.0, 1.0),
                                minHeight: 8,
                                borderRadius: BorderRadius.circular(8),
                                color: barColor,
                              ),
                              if (limit != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  isOver
                                      ? 'Melebihi batas '
                                            '${AppUiHelpers.formatCurrency(limit)}'
                                      : 'Batas anggaran: '
                                            '${AppUiHelpers.formatCurrency(limit)}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: isOver
                                        ? colorScheme.error
                                        : colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Transaksi Terbaru',
                      style: textTheme.titleMedium,
                    ),
                  ),
                  if (onViewAllTransactions != null)
                    TextButton(
                      onPressed: onViewAllTransactions,
                      child: const Text('Semua'),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              if (recentTransactions.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 36,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Belum ada transaksi pada bulan ini.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                Card(
                  child: Column(
                    children: recentTransactions.map((transaction) {
                      final category = categoryMap[transaction.categoryId];
                      final isIncome = transaction.isIncome;
                      final amountColor = isIncome
                          ? Colors.green.shade700
                          : colorScheme.error;
                      final iconColor = category != null
                          ? Color(category.colorValue)
                          : colorScheme.primary;

                      return ListTile(
                        onTap: () => _openDetail(context, transaction),
                        leading: CircleAvatar(
                          backgroundColor: iconColor.withValues(alpha: 0.14),
                          child: Icon(
                            AppUiHelpers.categoryIcon(
                              category?.iconKey ?? 'other',
                            ),
                            color: iconColor,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          category?.name ?? 'Tanpa Kategori',
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          transaction.note.trim().isEmpty
                              ? AppUiHelpers.formatShortDate(
                                  transaction.date,
                                )
                              : '${AppUiHelpers.formatShortDate(transaction.date)} '
                                    '• ${transaction.note.trim()}',
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Text(
                          '${isIncome ? '+' : '-'}'
                          '${AppUiHelpers.formatCurrency(transaction.amount)}',
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: amountColor,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _CategoryExpenseItem {
  const _CategoryExpenseItem({
    required this.categoryId,
    required this.category,
    required this.total,
    this.budgetLimit,
  });

  final String categoryId;
  final CategoryModel? category;
  final double total;
  final double? budgetLimit;
}

class _MonthSelectorBar extends StatelessWidget {
  const _MonthSelectorBar({
    required this.monthKey,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  final String monthKey;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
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
                style: Theme.of(context).textTheme.titleMedium,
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
    );
  }
}

class _TotalTile extends StatelessWidget {
  const _TotalTile({
    required this.icon,
    required this.label,
    required this.amount,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: textTheme.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            amount,
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
