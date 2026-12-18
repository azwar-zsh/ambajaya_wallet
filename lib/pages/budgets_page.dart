import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/budget_model.dart';
import '../models/category_model.dart';
import '../state/budget_state.dart';
import 'app_ui_helpers.dart';

/// Halaman pengelolaan anggaran bulanan per kategori pengeluaran.
///
/// Data anggaran dan realisasi pengeluaran dibaca dari [BudgetState].
class BudgetsPage extends StatelessWidget {
  const BudgetsPage({
    super.key,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  Future<void> _openBudgetForm(
    BuildContext context, {
    BudgetProgressItem? existing,
  }) async {
    final budgetState = context.read<BudgetState>();
    final categories = budgetState.expenseCategories;
    if (categories.isEmpty) {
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
        categories: categories,
        existingBudget: existing?.budget,
        existingCategory: existing?.category,
      ),
    );
    if (result == null || !context.mounted) return;

    try {
      final budget = BudgetModel(
        id: existing?.budget.id ?? budgetState.generateBudgetId(),
        categoryId: result.categoryId,
        month: budgetState.monthKey,
        limitAmount: result.limitAmount,
        syncStatus: BudgetModel.statusPending,
        updatedAt: DateTime.now(),
      );
      await budgetState.saveBudget(budget);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Anggaran berhasil disimpan.'
                : 'Anggaran berhasil diperbarui.',
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan anggaran: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _deleteBudget(
    BuildContext context,
    BudgetProgressItem item,
  ) async {
    final budgetState = context.read<BudgetState>();
    final categoryName = item.category?.name ?? 'kategori ini';
    final monthLabel = AppUiHelpers.formatMonthLabel(budgetState.monthKey);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Anggaran?'),
        content: Text(
          'Batas anggaran untuk "$categoryName" pada $monthLabel akan dihapus.',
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
    if (confirmed != true || !context.mounted) return;

    await budgetState.deleteBudget(item.budget.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Anggaran berhasil dihapus.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    // watch: halaman anggaran mengikuti state BudgetState secara reaktif.
    final budgetState = context.watch<BudgetState>();

    if (budgetState.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (budgetState.errorMessage != null) {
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
              Text(budgetState.errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => context.read<BudgetState>().load(),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final items = budgetState.items;
    final totalRatio = budgetState.totalLimit > 0
        ? budgetState.totalSpent / budgetState.totalLimit
        : 0.0;
    final overCount = budgetState.overBudgetCount;

    return RefreshIndicator(
      onRefresh: () => context.read<BudgetState>().load(),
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
                    onPressed: onPreviousMonth,
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      AppUiHelpers.formatMonthLabel(budgetState.monthKey),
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
          const SizedBox(height: 12),
          Card(
            color: overCount > 0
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
                      color: overCount > 0
                          ? colorScheme.onErrorContainer
                          : colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppUiHelpers.formatCurrency(budgetState.totalLimit),
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: overCount > 0
                          ? colorScheme.onErrorContainer
                          : colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: totalRatio.clamp(0.0, 1.0),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                    color: overCount > 0
                        ? colorScheme.error
                        : colorScheme.primary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    overCount > 0
                        ? 'Terpakai '
                              '${AppUiHelpers.formatCurrency(budgetState.totalSpent)}'
                              ' • $overCount kategori melewati batas'
                        : 'Terpakai '
                              '${AppUiHelpers.formatCurrency(budgetState.totalSpent)}'
                              ' dari ${items.length} kategori terpantau',
                    style: textTheme.bodySmall?.copyWith(
                      color: overCount > 0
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
            onPressed: () => _openBudgetForm(context),
            icon: const Icon(Icons.add_chart_rounded),
            label: const Text('Atur Anggaran Kategori'),
          ),
          const SizedBox(height: 16),
          if (items.isEmpty)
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
            ...items.map((item) {
              final limit = item.limit;
              final ratio = item.ratio;
              final isOver = item.isOver;
              final isNear = item.isNear;
              final remaining = item.remaining;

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
                            onPressed: () =>
                                _openBudgetForm(context, existing: item),
                            icon: const Icon(Icons.edit_rounded, size: 20),
                          ),
                          IconButton(
                            tooltip: 'Hapus anggaran',
                            onPressed: () => _deleteBudget(context, item),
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
                                ? 'Lebih '
                                      '${AppUiHelpers.formatCurrency(remaining.abs())}'
                                : 'Sisa '
                                      '${AppUiHelpers.formatCurrency(remaining)}',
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
    final cleaned = _limitController.text
        .trim()
        .replaceAll(' ', '')
        .replaceAll(',', '.');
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
                        child: Text(cat.name, overflow: TextOverflow.ellipsis),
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
        FilledButton(onPressed: _submit, child: const Text('Simpan')),
      ],
    );
  }
}
