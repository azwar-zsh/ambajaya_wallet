import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/auth_state.dart';
import '../state/settings_state.dart';
import '../state/transaction_state.dart';
import 'app_ui_helpers.dart';
import 'categories_page.dart';
import 'cloud_transactions_page.dart';

/// Halaman Pengaturan preferensi (shared_preferences), kategori, dan status sync.
///
/// Tema dan mata uang default dibaca/diubah melalui [SettingsState], email
/// pengguna dari [AuthState], dan antrean sinkronisasi dari [TransactionState].
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static const List<String> _currencyOptions = [
    'IDR',
    'USD',
    'SGD',
    'EUR',
    'MYR',
    'JPY',
    'GBP',
  ];

  void _selectCurrency(
    BuildContext context, {
    required String? currency,
    required String currentCurrency,
  }) {
    if (currency == null || currency == currentCurrency) return;
    context.read<SettingsState>().setDefaultCurrency(currency);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Mata uang default disimpan: $currency')),
    );
  }

  Future<void> _openCategories(BuildContext context) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const CategoriesPage()),
    );
  }

  Future<void> _openCloudData(BuildContext context) async {
    final uid = context.read<AuthState>().uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masuk dengan akun Firebase terlebih dahulu.'),
        ),
      );
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const CloudTransactionsPage()),
    );
  }

  /// Mengunggah antrean pending ke Cloud Firestore.
  Future<void> _syncNow(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final uid = context.read<AuthState>().uid;
    if (uid == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Masuk dengan akun Firebase terlebih dahulu.'),
        ),
      );
      return;
    }
    final message = await context.read<TransactionState>().syncPending(uid);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final userEmail = context.read<AuthState>().userEmail ?? '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: Text(
          'Sesi untuk $userEmail akan ditutup. '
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
    if (confirmed != true || !context.mounted) return;

    final authState = context.read<AuthState>();
    Navigator.of(context).pop();
    await authState.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final userEmail = context.select<AuthState, String>(
      (auth) => auth.userEmail ?? '',
    );
    final themeMode = context.select<SettingsState, ThemeMode>(
      (settings) => settings.themeMode,
    );
    final defaultCurrency = context.select<SettingsState, String>(
      (settings) => settings.defaultCurrency,
    );
    final pendingSyncCount = context.select<TransactionState, int>(
      (state) => state.pendingSyncCount,
    );
    final isCheckingSync = context.select<TransactionState, bool>(
      (state) => state.isLoading,
    );
    final isSyncing = context.select<TransactionState, bool>(
      (state) => state.isSyncing,
    );

    final selectedCurrency = _currencyOptions.contains(defaultCurrency)
        ? defaultCurrency
        : 'IDR';
    final pendingText = isSyncing
        ? 'Mengunggah data ke Firestore...'
        : isCheckingSync
        ? 'Memeriksa antrean lokal...'
        : pendingSyncCount == 0
        ? 'Semua data lokal sudah tersinkron ke Firestore.'
        : '$pendingSyncCount data menunggu sinkronisasi ke Firestore.';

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
                title: Text(userEmail, overflow: TextOverflow.ellipsis),
                subtitle: const Text('Akun aktif (Firebase Authentication)'),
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
                      selected: {themeMode},
                      onSelectionChanged: (selection) {
                        if (selection.isNotEmpty) {
                          context.read<SettingsState>().setThemeMode(
                            selection.first,
                          );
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
                          value: selectedCurrency,
                          isExpanded: true,
                          isDense: true,
                          items: _currencyOptions.map((code) {
                            return DropdownMenuItem<String>(
                              value: code,
                              child: Text(code),
                            );
                          }).toList(),
                          onChanged: (value) => _selectCurrency(
                            context,
                            currency: value,
                            currentCurrency: selectedCurrency,
                          ),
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
                    onTap: () => _openCategories(context),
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
                      pendingSyncCount > 0
                          ? Icons.cloud_upload_rounded
                          : Icons.cloud_done_rounded,
                      color: pendingSyncCount > 0
                          ? Colors.orange.shade800
                          : Colors.green.shade700,
                    ),
                    title: const Text('Status Sinkronisasi Offline'),
                    subtitle: Text(pendingText),
                    trailing: isSyncing
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Perbarui status',
                                onPressed: () =>
                                    context.read<TransactionState>().load(),
                                icon: const Icon(Icons.refresh_rounded),
                              ),
                              IconButton(
                                tooltip: 'Unggah ke Firestore',
                                onPressed: () => _syncNow(context),
                                icon: const Icon(Icons.cloud_upload_outlined),
                              ),
                            ],
                          ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    onTap: () => _openCloudData(context),
                    leading: const Icon(Icons.cloud_queue_rounded),
                    title: const Text('Data di Cloud (Realtime)'),
                    subtitle: const Text(
                      'Lihat transaksi yang sudah tersimpan di Firestore',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tekan ikon unggah untuk mengirim antrean pending ke Cloud '
              'Firestore. Data disimpan terpisah untuk setiap akun.',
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
              onPressed: () => _confirmLogout(context),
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