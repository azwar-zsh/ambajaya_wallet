import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category_model.dart';
import '../models/transaction_model.dart';
import '../state/budget_state.dart';
import '../state/transaction_state.dart';
import 'app_ui_helpers.dart';

/// Halaman tambah atau edit transaksi yang menyimpan langsung ke SQLite.
class TransactionFormPage extends StatefulWidget {
  const TransactionFormPage({
    super.key,
    this.existingTransaction,
    this.initialMonthKey,
    this.initialType,
  });

  /// Bila null, halaman berjalan dalam mode tambah transaksi baru.
  final TransactionModel? existingTransaction;

  /// Bulan default ('YYYY-MM') untuk mode tambah saat user sedang melihat bulan tertentu.
  final String? initialMonthKey;

  /// Jenis default ('income' atau 'expense') untuk mode tambah.
  final String? initialType;

  bool get isEditMode => existingTransaction != null;

  @override
  State<TransactionFormPage> createState() => _TransactionFormPageState();
}

class _TransactionFormPageState extends State<TransactionFormPage> {
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  bool _isLoadingCategories = true;
  bool _isSaving = false;
  String? _loadError;

  List<CategoryModel> _allCategories = [];
  late String _selectedType;
  String? _selectedCategoryId;
  late DateTime _selectedDate;

  String? _amountError;
  String? _categoryError;

  @override
  void initState() {
    super.initState();

    final existing = widget.existingTransaction;
    if (existing != null) {
      _selectedType = existing.type;
      _selectedCategoryId = existing.categoryId;
      _selectedDate = existing.date;
      _amountController.text = existing.amount % 1 == 0
          ? existing.amount.toInt().toString()
          : existing.amount.toString();
      _noteController.text = existing.note;
    } else {
      _selectedType = widget.initialType == TransactionModel.typeIncome
          ? TransactionModel.typeIncome
          : TransactionModel.typeExpense;
      _selectedDate = _resolveInitialDate(widget.initialMonthKey);
    }

    _loadCategories();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  DateTime _resolveInitialDate(String? monthKey) {
    final now = DateTime.now();
    if (monthKey == null || monthKey.isEmpty) return now;
    if (monthKey == AppUiHelpers.currentMonthKey(now)) return now;

    final parts = monthKey.split('-');
    if (parts.length != 2) return now;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    if (year == null || month == null || month < 1 || month > 12) return now;
    return DateTime(year, month, 1, now.hour, now.minute);
  }

  List<CategoryModel> get _filteredCategories {
    return _allCategories.where((cat) => cat.type == _selectedType).toList();
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isLoadingCategories = true;
      _loadError = null;
    });

    try {
      final categories = await context
          .read<TransactionState>()
          .fetchCategories();
      if (!mounted) return;
      setState(() {
        _allCategories = categories;
        _syncSelectedCategory();
        _isLoadingCategories = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Gagal memuat daftar kategori: $e';
        _isLoadingCategories = false;
      });
    }
  }

  void _syncSelectedCategory() {
    final options = _filteredCategories;
    if (options.isEmpty) {
      _selectedCategoryId = null;
      return;
    }
    final stillValid = options.any((cat) => cat.id == _selectedCategoryId);
    if (!stillValid) {
      _selectedCategoryId = options.first.id;
    }
  }

  void _onTypeChanged(String newType) {
    if (_selectedType == newType) return;
    setState(() {
      _selectedType = newType;
      _categoryError = null;
      _syncSelectedCategory();
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (picked == null || !mounted) return;

    setState(() {
      _selectedDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _selectedDate.hour,
        _selectedDate.minute,
      );
    });
  }

  double? _parseAmount(String raw) {
    final cleaned = raw.trim().replaceAll(' ', '').replaceAll(',', '.');
    final value = double.tryParse(cleaned);
    if (value == null || value.isNaN || value.isInfinite || value <= 0) {
      return null;
    }
    return value;
  }

  Future<void> _saveTransaction() async {
    final parsedAmount = _parseAmount(_amountController.text);
    final categoryId = _selectedCategoryId;

    String? amountError;
    String? categoryError;

    if (parsedAmount == null) {
      amountError = 'Masukkan nominal lebih dari 0 (tanpa titik ribuan).';
    }
    if (categoryId == null || categoryId.isEmpty) {
      categoryError = 'Pilih kategori terlebih dahulu.';
    }

    setState(() {
      _amountError = amountError;
      _categoryError = categoryError;
    });

    if (amountError != null || categoryError != null) return;

    setState(() => _isSaving = true);

    final transactionState = context.read<TransactionState>();
    final budgetState = context.read<BudgetState>();

    try {
      final now = DateTime.now();
      final note = _noteController.text.trim();
      final existing = widget.existingTransaction;

      if (existing == null) {
        // TODO (Azwar - REST API): isi originalAmount & originalCurrency saat
        // konversi kurs mata uang asing dari open.er-api.com sudah terhubung.
        final newTx = TransactionModel(
          id: transactionState.generateTransactionId(),
          amount: parsedAmount!,
          categoryId: categoryId!,
          type: _selectedType,
          date: _selectedDate,
          note: note,
          syncStatus: TransactionModel.statusPending,
          updatedAt: now,
        );
        await transactionState.addTransaction(newTx);
      } else {
        final updatedTx = existing.copyWith(
          amount: parsedAmount!,
          categoryId: categoryId!,
          type: _selectedType,
          date: _selectedDate,
          note: note,
          syncStatus: TransactionModel.statusPending,
          updatedAt: now,
        );
        await transactionState.updateTransaction(updatedTx);
      }

      // Realisasi anggaran ikut berubah saat transaksi disimpan.
      await budgetState.load();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Transaksi disimpan secara lokal (menunggu sync).'
                : 'Perubahan transaksi berhasil disimpan.',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan transaksi: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final existing = widget.existingTransaction;
    final filteredCategories = _filteredCategories;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditMode ? 'Edit Transaksi' : 'Tambah Transaksi'),
      ),
      body: SafeArea(
        child: _isLoadingCategories
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? Center(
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
                          Text(_loadError!, textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _loadCategories,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment<String>(
                              value: TransactionModel.typeExpense,
                              icon: Icon(Icons.arrow_upward_rounded),
                              label: Text('Pengeluaran'),
                            ),
                            ButtonSegment<String>(
                              value: TransactionModel.typeIncome,
                              icon: Icon(Icons.arrow_downward_rounded),
                              label: Text('Pemasukan'),
                            ),
                          ],
                          selected: {_selectedType},
                          onSelectionChanged: (selection) {
                            if (selection.isNotEmpty) {
                              _onTypeChanged(selection.first);
                            }
                          },
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          controller: _amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: 'Nominal (IDR)',
                            prefixText: 'Rp ',
                            helperText: 'Contoh: 25000 (tanpa titik ribuan)',
                            errorText: _amountError,
                          ),
                        ),
                        const SizedBox(height: 16),
                        InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Kategori',
                            prefixIcon: const Icon(Icons.category_rounded),
                            errorText: _categoryError,
                          ),
                          child: filteredCategories.isEmpty
                              ? Text(
                                  'Belum ada kategori untuk jenis ini. '
                                  'Tambahkan lewat menu Pengaturan > Kelola Kategori.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colorScheme.error,
                                  ),
                                )
                              : DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _selectedCategoryId,
                                    isExpanded: true,
                                    isDense: true,
                                    items: filteredCategories.map((cat) {
                                      return DropdownMenuItem<String>(
                                        value: cat.id,
                                        child: Row(
                                          children: [
                                            Icon(
                                              AppUiHelpers.categoryIcon(
                                                cat.iconKey,
                                              ),
                                              size: 20,
                                              color: Color(cat.colorValue),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                cat.name,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (value) {
                                      setState(() {
                                        _selectedCategoryId = value;
                                        _categoryError = null;
                                      });
                                    },
                                  ),
                                ),
                        ),
                        const SizedBox(height: 16),
                        InkWell(
                          onTap: _pickDate,
                          borderRadius: BorderRadius.circular(4),
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Tanggal Transaksi',
                              prefixIcon: Icon(Icons.calendar_today_rounded),
                              suffixIcon: Icon(Icons.edit_calendar_rounded),
                            ),
                            child: Text(
                              AppUiHelpers.formatShortDate(_selectedDate),
                              style: textTheme.bodyLarge,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _noteController,
                          maxLines: 2,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            labelText: 'Catatan (opsional)',
                            hintText: 'Misalnya: Makan siang di kantin',
                            prefixIcon: Icon(Icons.notes_rounded),
                          ),
                        ),
                        if (existing != null && existing.isForeignCurrency) ...[
                          const SizedBox(height: 14),
                          Card(
                            color: colorScheme.surfaceContainerHighest,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.currency_exchange_rounded,
                                    size: 20,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Nominal asal tercatat: '
                                      '${AppUiHelpers.formatCurrency(existing.originalAmount!, currency: existing.originalCurrency!)}',
                                      style: textTheme.bodySmall,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        FilledButton.icon(
                          onPressed: _isSaving ? null : _saveTransaction,
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save_rounded),
                          label: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              _isSaving
                                  ? 'Menyimpan...'
                                  : widget.isEditMode
                                      ? 'Simpan Perubahan'
                                      : 'Simpan Transaksi',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }
}