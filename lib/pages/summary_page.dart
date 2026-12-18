import 'package:material_ui/material_ui.dart';

import '../models/budget_model.dart';
import '../models/category_model.dart';
import '../models/transaction_model.dart';
import '../storage/database_helper.dart';
import 'app_ui_helpers.dart';
import 'transaction_detail_page.dart';

/// Halaman Ringkasan saldo, pengeluaran per kategori, dan peringatan anggaran.
class SummaryPage extends StatefulWidget {
  const SummaryPage({
    super.key,
    required this.monthKey,
    required this.onPreviousMonth,
    required this.onNextMonth,
    this.refreshTick = 0,
    this.database,
    this.onViewAllTransactions,
    this.onOpenBudgets,
    this.onEditTransaction,
    this.onDataChanged,
  });

  final String monthKey;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final int refreshTick;
  final DatabaseHelper? database;
  final VoidCallback? onViewAllTransactions;
  final VoidCallback? onOpenBudgets;
  final Future<bool?> Function(TransactionModel transaction)? onEditTransaction;
  final VoidCallback? onDataChanged;

  @override
  State<SummaryPage> createState() => _SummaryPageState();
}

class _SummaryPageState extends State<SummaryPage> {
  late final DatabaseHelper _db;
  bool _isLoading = true;
  String? _errorMessage;

  double _income = 0;
  double _expense = 0;
  double _balance = 0;
  int _pendingSyncCount = 0;

  Map<String, CategoryModel> _categories = {};
  List<_CategoryExpenseItem> _expenseBreakdown = [];
  List<String> _overBudgetNames = [];
  List<TransactionModel> _recentTransactions = [];

  @override
  void initState() {
    super.initState();
    _db = widget.database ?? DatabaseHelper.instance;
    _loadSummary();
  }

  @override
  void didUpdateWidget(covariant SummaryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.monthKey != widget.monthKey ||
        oldWidget.refreshTick != widget.refreshTick) {
      _loadSummary();
    }
  }

  Future<void> _loadSummary() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final List<CategoryModel> categories = await _db.getCategories();
      final Map<String, double> totals =
          await _db.getMonthlyTotals(widget.monthKey);
      final Map<String, double> expenseByCategory =
          await _db.getExpenseByCategory(widget.monthKey);
      final List<BudgetModel> budgets =
          await _db.getBudgetsByMonth(widget.monthKey);
      final List<TransactionModel> transactions =
          await _db.getTransactions(month: widget.monthKey);
      final int pendingCount = await _db.countPendingSyncItems();

      final categoryMap = <String, CategoryModel>{};
      for (final category in categories) {
        categoryMap[category.id] = category;
      }

      final budgetLimitMap = <String, double>{};
      final overBudget = <String>[];
      for (final budget in budgets) {
        budgetLimitMap[budget.categoryId] = budget.limitAmount;
        final spent = expenseByCategory[budget.categoryId] ?? 0;
        if (spent > budget.limitAmount) {
          overBudget.add(categoryMap[budget.categoryId]?.name ?? 'Kategori');
        }
      }

      final breakdown = <_CategoryExpenseItem>[];
      expenseByCategory.forEach((categoryId, total) {
        if (total > 0) {
          breakdown.add(
            _CategoryExpenseItem(
              categoryId: categoryId,
              category: categoryMap[categoryId],
              total: total,
              budgetLimit: budgetLimitMap[categoryId],
            ),
          );
        }
      });
      breakdown.sort((a, b) => b.total.compareTo(a.total));

      if (!mounted) return;
      setState(() {
        _categories = categoryMap;
        _income = totals['income'] ?? 0;
        _expense = totals['expense'] ?? 0;
        _balance = totals['balance'] ?? 0;
        _pendingSyncCount = pendingCount;
        _expenseBreakdown = breakdown;
        _overBudgetNames = overBudget;
        _recentTransactions = transactions.take(5).toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat ringkasan: $e';
        _isLoading = false;
      });
    }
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
      await _loadSummary();
      widget.onDataChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline_rounded, size: 48, color: colorScheme.error),
              const SizedBox(height: 12),
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadSummary,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadSummary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          _MonthSelectorBar(
            monthKey: widget.monthKey,
            onPreviousMonth: widget.onPreviousMonth,
            onNextMonth: widget.onNextMonth,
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
                    AppUiHelpers.formatCurrency(_balance),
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
                          amount: AppUiHelpers.formatCurrency(_income),
                          color: Colors.green.shade800,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _TotalTile(
                          icon: Icons.arrow_upward_rounded,
                          label: 'Pengeluaran',
                          amount: AppUiHelpers.formatCurrency(_expense),
                          color: colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                  if (_pendingSyncCount > 0) ...[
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
                            '$_pendingSyncCount data menunggu sinkronisasi (offline)',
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
          if (_overBudgetNames.isNotEmpty) ...[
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
                            'Kategori: ${_overBudgetNames.join(', ')}',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onErrorContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.onOpenBudgets != null)
                      TextButton(
                        onPressed: widget.onOpenBudgets,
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
          if (_expenseBreakdown.isEmpty)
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
                  children: _expenseBreakdown.map((item) {
                    final share = _expense > 0 ? (item.total / _expense) : 0.0;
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
                                  ? 'Melebihi batas ${AppUiHelpers.formatCurrency(limit)}'
                                  : 'Batas anggaran: ${AppUiHelpers.formatCurrency(limit)}',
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
                child: Text('Transaksi Terbaru', style: textTheme.titleMedium),
              ),
              if (widget.onViewAllTransactions != null)
                TextButton(
                  onPressed: widget.onViewAllTransactions,
                  child: const Text('Semua'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (_recentTransactions.isEmpty)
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
                children: _recentTransactions.map((tx) {
                  final category = _categories[tx.categoryId];
                  final isIncome = tx.isIncome;
                  final amountColor =
                      isIncome ? Colors.green.shade700 : colorScheme.error;
                  final iconColor = category != null
                      ? Color(category.colorValue)
                      : colorScheme.primary;

                  return ListTile(
                    onTap: () => _openDetail(tx),
                    leading: CircleAvatar(
                      backgroundColor: iconColor.withValues(alpha: 0.14),
                      child: Icon(
                        AppUiHelpers.categoryIcon(category?.iconKey ?? 'other'),
                        color: iconColor,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      category?.name ?? 'Tanpa Kategori',
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      tx.note.trim().isEmpty
                          ? AppUiHelpers.formatShortDate(tx.date)
                          : '${AppUiHelpers.formatShortDate(tx.date)} • ${tx.note.trim()}',
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Text(
                      '${isIncome ? '+' : '-'}${AppUiHelpers.formatCurrency(tx.amount)}',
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