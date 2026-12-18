import 'package:material_ui/material_ui.dart';

import '../storage/database_helper.dart';
import '../storage/prefs_service.dart';
import 'app_ui_helpers.dart';
import 'categories_page.dart';

/// Halaman Pengaturan preferensi (shared_preferences), kategori, dan status sync.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.userEmail,
    required this.themeMode,
    required this.defaultCurrency,
    required this.onThemeModeChanged,
    required this.onDefaultCurrencyChanged,
    required this.onLogout,
    this.prefsService,
    this.database,
    this.onDataChanged,
  });

  final String userEmail;
  final ThemeMode themeMode;
  final String defaultCurrency;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<String> onDefaultCurrencyChanged;
  final VoidCallback onLogout;
  final PrefsService? prefsService;
  final DatabaseHelper? database;
  final VoidCallback? onDataChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const List<String> _currencyOptions = [
    'IDR',
    'USD',
    'SGD',
    'EUR',
    'MYR',
    'JPY',
    'GBP',
  ];

  late final DatabaseHelper _db;
  late ThemeMode _selectedThemeMode;
  late String _selectedCurrency;
  int? _pendingSyncCount;

  @override
  void initState() {
    super.initState();
    _db = widget.database ?? DatabaseHelper.instance;
    _selectedThemeMode = widget.themeMode;
    _selectedCurrency = _currencyOptions.contains(widget.defaultCurrency)
        ? widget.defaultCurrency
        : 'IDR';
    _loadPendingCount();
  }

  Future<void> _loadPendingCount() async {
    try {
      final count = await _db.countPendingSyncItems();
      if (!mounted) return;
      setState(() => _pendingSyncCount = count);
    } catch (_) {
      if (!mounted) return;
      setState(() => _pendingSyncCount = null);
    }
  }

  void _selectThemeMode(ThemeMode mode) {
    setState(() => _selectedThemeMode = mode);
    widget.onThemeModeChanged(mode);
  }

  void _selectCurrency(String? currency) {
    if (currency == null || currency == _selectedCurrency) return;
    setState(() => _selectedCurrency = currency);
    widget.onDefaultCurrencyChanged(currency);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Mata uang default disimpan: $currency'),
      ),
    );
  }

  Future<void> _openCategories() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CategoriesPage(
          database: _db,
          onDataChanged: widget.onDataChanged,
        ),
      ),
    );
    if (!mounted) return;
    if (changed == true) {
      widget.onDataChanged?.call();
    }
    await _loadPendingCount();
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: Text(
          'Sesi untuk ${widget.userEmail} akan ditutup. '
          'Data lokal di perangkat tetap tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    Navigator.of(context).pop();
    widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final pendingText = _pendingSyncCount == null
        ? 'Memeriksa antrean lokal...'
        : _pendingSyncCount == 0
            ? 'Semua data lokal sudah ditandai tersinkron.'
            : '$_pendingSyncCount data menunggu sinkronisasi ke Firestore.';

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: colorScheme.primaryContainer,
                  child: Icon(
                    Icons.person_rounded,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                title: Text(
                  widget.userEmail,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: const Text('Akun aktif (mode lokal sementara)'),
              ),
            ),
            const SizedBox(height: 16),
            Text('Tampilan & Preferensi', style: textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Mode Tema', style: textTheme.labelLarge),
                    const SizedBox(height: 10),
                    SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto_rounded),
                          label: Text('Sistem'),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_rounded),
                          label: Text('Terang'),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_rounded),
                          label: Text('Gelap'),
                        ),
                      ],
                      selected: {_selectedThemeMode},
                      onSelectionChanged: (selection) {
                        if (selection.isNotEmpty) {
                          _selectThemeMode(selection.first);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Mata Uang Default',
                        prefixIcon: Icon(Icons.payments_outlined),
                        helperText: 'Tersimpan otomatis di shared_preferences',
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedCurrency,
                          isExpanded: true,
                          isDense: true,
                          items: _currencyOptions.map((code) {
                            return DropdownMenuItem<String>(
                              value: code,
                              child: Text(code),
                            );
                          }).toList(),
                          onChanged: _selectCurrency,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Data Lokal & Kategori', style: textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    onTap: _openCategories,
                    leading: const Icon(Icons.category_rounded),
                    title: const Text('Kelola Kategori'),
                    subtitle: const Text(
                      'Tambah, ubah, atau hapus kategori pemasukan & pengeluaran',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(
                      (_pendingSyncCount ?? 0) > 0
                          ? Icons.cloud_upload_rounded
                          : Icons.cloud_done_rounded,
                      color: (_pendingSyncCount ?? 0) > 0
                          ? Colors.orange.shade800
                          : Colors.green.shade700,
                    ),
                    title: const Text('Status Sinkronisasi Offline'),
                    subtitle: Text(pendingText),
                    trailing: IconButton(
                      tooltip: 'Perbarui status',
                      onPressed: _loadPendingCount,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Catatan: tombol unggah antrean pending ke Cloud Firestore '
              'akan dihubungkan pada tahap integrasi Firebase (Rendi).',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Card(
              child: ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text('AmbaJaya Wallet (KasKu)'),
                subtitle: Text(
                  'Versi 1.0.0+1 • Bulan aktif: '
                  '${AppUiHelpers.formatMonthLabel(AppUiHelpers.currentMonthKey())}',
                ),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _confirmLogout,
              style: OutlinedButton.styleFrom(
                foregroundColor: colorScheme.error,
                side: BorderSide(color: colorScheme.error),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Keluar dari Akun'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}