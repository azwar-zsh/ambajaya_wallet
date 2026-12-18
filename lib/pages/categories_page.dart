import 'package:material_ui/material_ui.dart';

import '../models/category_model.dart';
import '../storage/database_helper.dart';
import 'app_ui_helpers.dart';

/// Halaman pengelolaan kategori pemasukan dan pengeluaran berbasis SQLite.
class CategoriesPage extends StatefulWidget {
  const CategoriesPage({
    super.key,
    this.database,
    this.onDataChanged,
  });

  final DatabaseHelper? database;
  final VoidCallback? onDataChanged;

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  late final DatabaseHelper _db;
  bool _isLoading = true;
  bool _hasChanged = false;
  String? _errorMessage;

  String? _selectedType;
  List<CategoryModel> _categories = [];

  @override
  void initState() {
    super.initState();
    _db = widget.database ?? DatabaseHelper.instance;
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final rows = await _db.getCategories(type: _selectedType);
      if (!mounted) return;
      setState(() {
        _categories = rows;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat kategori: $e';
        _isLoading = false;
      });
    }
  }

  void _changeTypeFilter(String? type) {
    if (_selectedType == type) return;
    setState(() => _selectedType = type);
    _loadCategories();
  }

  Future<void> _openCategoryForm({CategoryModel? existing}) async {
    final result = await showDialog<_CategoryFormResult>(
      context: context,
      builder: (_) => _CategoryFormDialog(existing: existing),
    );
    if (result == null || !mounted) return;

    try {
      if (existing == null) {
        final newCategory = CategoryModel(
          id: _db.generateId(),
          name: result.name,
          type: result.type,
          iconKey: result.iconKey,
          colorValue: result.colorValue,
          syncStatus: CategoryModel.statusPending,
        );
        await _db.upsertCategory(newCategory);
      } else {
        final updated = existing.copyWith(
          name: result.name,
          type: result.type,
          iconKey: result.iconKey,
          colorValue: result.colorValue,
          syncStatus: CategoryModel.statusPending,
        );
        await _db.updateCategory(updated);
      }

      if (!mounted) return;
      _hasChanged = true;
      widget.onDataChanged?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Kategori baru ditambahkan.'
                : 'Kategori berhasil diperbarui.',
          ),
        ),
      );
      await _loadCategories();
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
    final usageCount = await _db.countTransactionsByCategory(category.id);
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

    await _db.deleteCategory(category.id);
    if (!mounted) return;
    _hasChanged = true;
    widget.onDataChanged?.call();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kategori berhasil dihapus.')),
    );
    await _loadCategories();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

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
                child: _buildBody(colorScheme, textTheme),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(ColorScheme colorScheme, TextTheme textTheme) {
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
                onPressed: _loadCategories,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (_categories.isEmpty) {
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
      onRefresh: _loadCategories,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        itemCount: _categories.length,
        separatorBuilder: (_, _) => const SizedBox(height: 6),
        itemBuilder: (context, index) {
          final category = _categories[index];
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
                    child: Text(
                      category.name,
                      overflow: TextOverflow.ellipsis,
                    ),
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
              subtitle: Text(category.isIncome ? 'Pemasukan' : 'Pengeluaran'),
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
        FilledButton(
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}