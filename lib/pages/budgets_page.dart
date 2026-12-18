import 'package:material_ui/material_ui.dart';

import '../models/budget_model.dart';
import '../models/category_model.dart';
import '../storage/database_helper.dart';
import 'app_ui_helpers.dart';

/// Halaman pengelolaan anggaran bulanan per kategori pengeluaran.
class BudgetsPage extends StatefulWidget {
  const BudgetsPage({
    super.key,
    required this.monthKey,
    required this.onPreviousMonth,
    required this.onNextMonth,
    this.refreshTick = 0,
    this.database,
    this.onDataChanged,
  });

  final String monthKey;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final int refreshTick;
  final DatabaseHelper? database;
  final VoidCallback? onDataChanged;

  @override
  State<BudgetsPage> createState() => _BudgetsPageState();
}

class _BudgetsPageState extends State<BudgetsPage> {
  late final DatabaseHelper _db;
  bool _isLoading = true;
  String? _errorMessage;

  List<CategoryModel> _expenseCategories = [];
  List<_BudgetViewItem> _items = [];
  double _totalLimit = 0;
  double _totalSpent = 0;
  int _overBudgetCount = 0;

  @override
  void initState() {
    super.initState();
    _db = widget.database ?? DatabaseHelper.instance;
    _loadBudgets();
  }

  @override
  void didUpdateWidget(covariant BudgetsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.monthKey != widget.monthKey ||
        oldWidget.refreshTick != widget.refreshTick) {
      _loadBudgets();
    }
  }

  Future<void> _loadBudgets() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final categories = await _db.getCategories(
        type: CategoryModel.typeExpense,
      );
      final budgets = await _db.getBudgetsByMonth(widget.monthKey);
      final expenseByCategory = await _db.getExpenseByCategory(widget.monthKey);

      final categoryMap = <String, CategoryModel>{};
      for (final category in categories) {
        categoryMap[category.id] = category;
      }

      var totalLimit = 0.0;
      var totalSpent = 0.0;
      var overCount = 0;
      final viewItems = <_BudgetViewItem>[];

      for (final budget in budgets) {
        final spent = expenseByCategory[budget.categoryId] ?? 0.0;
        totalLimit += budget.limitAmount;
        totalSpent += spent;
        if (spent > budget.limitAmount) {
          overCount++;
        }
        viewItems.add(
          _BudgetViewItem(
            budget: budget,
            category: categoryMap[budget.categoryId],
            spent: spent,
          ),
        );
      }

      viewItems.sort((a, b) {
        final nameA = a.category?.name ?? '';
        final nameB = b.category?.name ?? '';
        return nameA.compareTo(nameB);
      });

      if (!mounted) return;
      setState(() {
        _expenseCategories = categories;
        _items = viewItems;
        _totalLimit = totalLimit;
        _totalSpent = totalSpent;
        _overBudgetCount = overCount;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat anggaran: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _openBudgetForm({_BudgetViewItem? existing}) async {
    if (_expenseCategories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tambahkan kategori pengeluaran dulu di Pengaturan > Kelola Kategori.',
          ),
        ),
      );
      return;
    }

    final result = await showDialog<_BudgetFormResult>(
      context: context,
      builder: (_) => _BudgetFormDialog(
        categories: _expenseCategories,
        existingBudget: existing?.budget,
        existingCategory: existing?.category,
      ),
    );
    if (result == null || !mounted) return;

    try {
      final budget = BudgetModel(
        id: existing?.budget.id ?? _db.generateId(),
        categoryId: result.categoryId,
        month: widget.monthKey,
        limitAmount: result.limitAmount,
        syncStatus: BudgetModel.statusPending,
        updatedAt: DateTime.now(),
      );
      await _db.saveBudget(budget);
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Anggaran berhasil disimpan.'
                : 'Anggaran berhasil diperbarui.',
          ),
        ),
      );
      await _loadBudgets();
      widget.onDataChanged?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan anggaran: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _deleteBudget(_BudgetViewItem item) async {
    final categoryName = item.category?.name ?? 'kategori ini';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Anggaran?'),
        content: Text(
          'Batas anggaran untuk "$categoryName" pada '
          '${AppUiHelpers.formatMonthLabel(widget.monthKey)} akan dihapus.',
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

    await _db.deleteBudget(item.budget.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Anggaran berhasil dihapus.')),
    );
    await _loadBudgets();
    widget.onDataChanged?.call();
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
              Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: colorScheme.error,
              ),
              const SizedBox(height: 12),
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadBudgets,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final totalRatio = _totalLimit > 0 ? (_totalSpent / _totalLimit) : 0.0;

    return RefreshIndicator(
      onRefresh: _loadBudgets,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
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
          const SizedBox(height: 12),
          Card(
            color: _overBudgetCount > 0
                ? colorScheme.errorContainer
                : colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total Anggaran Terpasang',
                    style: textTheme.labelLarge?.copyWith(
                      color: _overBudgetCount > 0
                          ? colorScheme.onErrorContainer
                          : colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppUiHelpers.formatCurrency(_totalLimit),
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: _overBudgetCount > 0
                          ? colorScheme.onErrorContainer
                          : colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: totalRatio.clamp(0.0, 1.0),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                    color: _overBudgetCount > 0
                        ? colorScheme.error
                        : colorScheme.primary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _overBudgetCount > 0
                        ? 'Terpakai ${AppUiHelpers.formatCurrency(_totalSpent)} • '
                            '$_overBudgetCount kategori melewati batas'
                        : 'Terpakai ${AppUiHelpers.formatCurrency(_totalSpent)} '
                            'dari ${_items.length} kategori terpantau',
                    style: textTheme.bodySmall?.copyWith(
                      color: _overBudgetCount > 0
                          ? colorScheme.onErrorContainer
                          : colorScheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: () => _openBudgetForm(),
            icon: const Icon(Icons.add_chart_rounded),
            label: const Text('Atur Anggaran Kategori'),
          ),
          const SizedBox(height: 16),
          if (_items.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.pie_chart_outline_rounded,
                      size: 48,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Belum ada anggaran bulan ini',
                      style: textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tetapkan batas pengeluaran per kategori agar peringatan '
                      'otomatis aktif saat mendekati atau melebihi batas.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            ..._items.map((item) {
              final limit = item.budget.limitAmount;
              final ratio = limit > 0 ? item.spent / limit : 0.0;
              final isOver = ratio > 1.0;
              final isNear = !isOver && ratio >= 0.8;
              final remaining = limit - item.spent;

              final Color statusColor;
              final String statusLabel;
              if (isOver) {
                statusColor = colorScheme.error;
                statusLabel = 'Terlampaui';
              } else if (isNear) {
                statusColor = Colors.orange.shade800;
                statusLabel = 'Hampir Habis';
              } else {
                statusColor = Colors.green.shade700;
                statusLabel = 'Aman';
              }

              final iconColor = item.category != null
                  ? Color(item.category!.colorValue)
                  : colorScheme.primary;

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: iconColor.withValues(alpha: 0.14),
                            child: Icon(
                              AppUiHelpers.categoryIcon(
                                item.category?.iconKey ?? 'other',
                              ),
                              color: iconColor,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.category?.name ?? 'Kategori',
                                        style: textTheme.titleSmall,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (item.budget.isPending) ...[
                                      const SizedBox(width: 4),
                                      Tooltip(
                                        message: 'Menunggu sinkronisasi',
                                        child: Icon(
                                          Icons.cloud_upload_rounded,
                                          size: 14,
                                          color: Colors.orange.shade800,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                Text(
                                  statusLabel,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: statusColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit batas',
                            onPressed: () => _openBudgetForm(existing: item),
                            icon: const Icon(Icons.edit_rounded, size: 20),
                          ),
                          IconButton(
                            tooltip: 'Hapus anggaran',
                            onPressed: () => _deleteBudget(item),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: ratio.clamp(0.0, 1.0),
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(8),
                        color: statusColor,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${AppUiHelpers.formatCurrency(item.spent)} / '
                              '${AppUiHelpers.formatCurrency(limit)}',
                              style: textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isOver
                                ? 'Lebih ${AppUiHelpers.formatCurrency(remaining.abs())}'
                                : 'Sisa ${AppUiHelpers.formatCurrency(remaining)}',
                            style: textTheme.bodySmall?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _BudgetViewItem {
  const _BudgetViewItem({
    required this.budget,
    required this.category,
    required this.spent,
  });

  final BudgetModel budget;
  final CategoryModel? category;
  final double spent;
}

class _BudgetFormResult {
  const _BudgetFormResult({
    required this.categoryId,
    required this.limitAmount,
  });

  final String categoryId;
  final double limitAmount;
}

class _BudgetFormDialog extends StatefulWidget {
  const _BudgetFormDialog({
    required this.categories,
    this.existingBudget,
    this.existingCategory,
  });

  final List<CategoryModel> categories;
  final BudgetModel? existingBudget;
  final CategoryModel? existingCategory;

  @override
  State<_BudgetFormDialog> createState() => _BudgetFormDialogState();
}

class _BudgetFormDialogState extends State<_BudgetFormDialog> {
  final TextEditingController _limitController = TextEditingController();
  late String _selectedCategoryId;
  String? _limitError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingBudget;
    if (existing != null) {
      _selectedCategoryId = existing.categoryId;
      _limitController.text = existing.limitAmount % 1 == 0
          ? existing.limitAmount.toInt().toString()
          : existing.limitAmount.toString();
    } else {
      _selectedCategoryId = widget.categories.first.id;
    }
  }

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  void _submit() {
    final cleaned =
        _limitController.text.trim().replaceAll(' ', '').replaceAll(',', '.');
    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed.isNaN || parsed.isInfinite || parsed <= 0) {
      setState(() {
        _limitError = 'Masukkan batas lebih dari 0.';
      });
      return;
    }
    Navigator.of(context).pop(
      _BudgetFormResult(categoryId: _selectedCategoryId, limitAmount: parsed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existingBudget != null;
    return AlertDialog(
      title: Text(isEdit ? 'Edit Anggaran' : 'Atur Anggaran'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isEdit)
              InputDecorator(
                decoration: const InputDecoration(labelText: 'Kategori'),
                child: Text(widget.existingCategory?.name ?? 'Kategori'),
              )
            else
              InputDecorator(
                decoration: const InputDecoration(labelText: 'Kategori'),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedCategoryId,
                    isExpanded: true,
                    isDense: true,
                    items: widget.categories.map((cat) {
                      return DropdownMenuItem<String>(
                        value: cat.id,
                        child: Text(
                          cat.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedCategoryId = value);
                      }
                    },
                  ),
                ),
              ),
            const SizedBox(height: 14),
            TextField(
              controller: _limitController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Batas Bulanan (IDR)',
                prefixText: 'Rp ',
                helperText: isEdit
                    ? 'Contoh: 500000'
                    : 'Jika kategori sudah diatur, batas akan diperbarui.',
                errorText: _limitError,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}