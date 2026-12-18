import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category_model.dart';
import '../state/budget_state.dart';
import '../state/transaction_state.dart';
import 'app_ui_helpers.dart';

/// Halaman pengelolaan kategori pemasukan dan pengeluaran berbasis SQLite.
///
/// Daftar kategori dibaca dari [TransactionState]; setiap perubahan memicu
/// muat ulang state transaksi dan anggaran.
class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key});

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  bool _hasChanged = false;
  String? _selectedType;

  void _changeTypeFilter(String? type) {
    if (_selectedType == type) return;
    setState(() => _selectedType = type);
  }

  Future<void> _openCategoryForm({CategoryModel? existing}) async {
    final result = await showDialog<_CategoryFormResult>(
      context: context,
      builder: (_) => _CategoryFormDialog(existing: existing),
    );
    if (result == null || !mounted) return;

    final transactionState = context.read<TransactionState>();
    final budgetState = context.read<BudgetState>();

    try {
      if (existing == null) {
        final newCategory = CategoryModel(
          id: transactionState.generateCategoryId(),
          name: result.name,
          type: result.type,
          iconKey: result.iconKey,
          colorValue: result.colorValue,
          syncStatus: CategoryModel.statusPending,
        );
        await transactionState.addCategory(newCategory);
      } else {
        final updated = existing.copyWith(
          name: result.name,
          type: result.type,
          iconKey: result.iconKey,
          colorValue: result.colorValue,
          syncStatus: CategoryModel.statusPending,
        );
        await transactionState.updateCategory(updated);
      }
      await budgetState.load();

      if (!mounted) return;
      _hasChanged = true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Kategori baru ditambahkan.'
                : 'Kategori berhasil diperbarui.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan kategori: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _deleteCategory(CategoryModel category) async {
    final transactionState = context.read<TransactionState>();
    final budgetState = context.read<BudgetState>();

    final usageCount = await transactionState.countTransactionsByCategory(
      category.id,
    );
    if (!mounted) return;

    if (usageCount > 0) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Kategori Sedang Dipakai'),
          content: Text(
            'Kategori "${category.name}" masih digunakan oleh $usageCount '
            'transaksi sehingga tidak bisa dihapus. Hapus atau pindahkan '
            'transaksi tersebut terlebih dahulu.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Kategori?'),
        content: Text(
          'Kategori "${category.name}" (beserta anggaran terkait bila ada) '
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

    try {
      await transactionState.deleteCategory(category.id);
      await budgetState.load();
      if (!mounted) return;
      _hasChanged = true;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kategori berhasil dihapus.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghapus kategori: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final transactionState = context.watch<TransactionState>();

    return PopScope(
      canPop: !_hasChanged,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.of(context).pop(true);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Kelola Kategori')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openCategoryForm(),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Kategori'),
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Wrap(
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
                      selected: _selectedType == CategoryModel.typeExpense,
                      onSelected: (_) =>
                          _changeTypeFilter(CategoryModel.typeExpense),
                    ),
                    ChoiceChip(
                      label: const Text('Pemasukan'),
                      selected: _selectedType == CategoryModel.typeIncome,
                      onSelected: (_) =>
                          _changeTypeFilter(CategoryModel.typeIncome),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _buildBody(
                  context,
                  transactionState,
                  colorScheme,
                  textTheme,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    TransactionState transactionState,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    if (transactionState.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (transactionState.errorMessage != null) {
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
              Text(transactionState.errorMessage!, textAlign: TextAlign.center),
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

    final selectedType = _selectedType;
    final categories = selectedType == null
        ? transactionState.categories
        : transactionState.categories
              .where((category) => category.type == selectedType)
              .toList();

    if (categories.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Belum ada kategori untuk filter ini.',
            style: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => context.read<TransactionState>().load(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(height: 6),
        itemBuilder: (context, index) {
          final category = categories[index];
          final iconColor = Color(category.colorValue);

          return Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: iconColor.withValues(alpha: 0.16),
                child: Icon(
                  AppUiHelpers.categoryIcon(category.iconKey),
                  color: iconColor,
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(category.name, overflow: TextOverflow.ellipsis),
                  ),
                  if (category.isPending) ...[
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
              subtitle: Text(
                category.isIncome ? 'Pemasukan' : 'Pengeluaran',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Edit kategori',
                    onPressed: () => _openCategoryForm(existing: category),
                    icon: const Icon(Icons.edit_rounded),
                  ),
                  IconButton(
                    tooltip: 'Hapus kategori',
                    onPressed: () => _deleteCategory(category),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: colorScheme.error,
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

class _CategoryFormResult {
  const _CategoryFormResult({
    required this.name,
    required this.type,
    required this.iconKey,
    required this.colorValue,
  });

  final String name;
  final String type;
  final String iconKey;
  final int colorValue;
}

class _CategoryFormDialog extends StatefulWidget {
  const _CategoryFormDialog({this.existing});

  final CategoryModel? existing;

  @override
  State<_CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<_CategoryFormDialog> {
  final TextEditingController _nameController = TextEditingController();
  late String _selectedType;
  late String _selectedIconKey;
  late int _selectedColorValue;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _nameController.text = existing.name;
      _selectedType = existing.type;
      _selectedIconKey = existing.iconKey;
      _selectedColorValue = existing.colorValue;
    } else {
      _selectedType = CategoryModel.typeExpense;
      _selectedIconKey = AppUiHelpers.availableIconKeys.first;
      _selectedColorValue = AppUiHelpers.availableColorValues.first;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Nama kategori wajib diisi.');
      return;
    }
    Navigator.of(context).pop(
      _CategoryFormResult(
        name: name,
        type: _selectedType,
        iconKey: _selectedIconKey,
        colorValue: _selectedColorValue,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isEdit = widget.existing != null;

    return AlertDialog(
      title: Text(isEdit ? 'Edit Kategori' : 'Tambah Kategori'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Nama Kategori',
                hintText: 'Misalnya: Kesehatan',
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment<String>(
                  value: CategoryModel.typeExpense,
                  label: Text('Pengeluaran'),
                ),
                ButtonSegment<String>(
                  value: CategoryModel.typeIncome,
                  label: Text('Pemasukan'),
                ),
              ],
              selected: {_selectedType},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) {
                  setState(() => _selectedType = selection.first);
                }
              },
            ),
            const SizedBox(height: 14),
            Text('Pilih Ikon', style: textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AppUiHelpers.availableIconKeys.map((key) {
                final isSelected = key == _selectedIconKey;
                return InkWell(
                  onTap: () => setState(() => _selectedIconKey = key),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Color(_selectedColorValue).withValues(alpha: 0.2)
                          : colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? Color(_selectedColorValue)
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      AppUiHelpers.categoryIcon(key),
                      size: 20,
                      color: isSelected
                          ? Color(_selectedColorValue)
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Text('Pilih Warna', style: textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AppUiHelpers.availableColorValues.map((colorVal) {
                final isSelected = colorVal == _selectedColorValue;
                return InkWell(
                  onTap: () => setState(() => _selectedColorValue = colorVal),
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Color(colorVal),
                      shape: BoxShape.circle,
                      border: isSelected
                          ? Border.all(color: colorScheme.onSurface, width: 2.5)
                          : null,
                    ),
                    child: isSelected
                        ? const Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: Colors.white,
                          )
                        : null,
                  ),
                );
              }).toList(),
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
