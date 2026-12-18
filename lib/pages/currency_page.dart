import 'package:material_ui/material_ui.dart';

import '../storage/prefs_service.dart';

/// Halaman Kurs Mata Uang (kerangka UI siap dihubungkan REST API oleh Azwar).
class CurrencyPage extends StatelessWidget {
  const CurrencyPage({
    super.key,
    required this.defaultCurrency,
    this.prefsService,
  });

  final String defaultCurrency;
  final PrefsService? prefsService;

  static const List<String> _referenceCurrencies = [
    'USD',
    'SGD',
    'EUR',
    'MYR',
    'JPY',
    'GBP',
    'IDR',
  ];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final cachedUpdatedAt = prefsService?.getCachedRatesUpdatedAt();
    final targetCodes = _referenceCurrencies
        .where((code) => code != defaultCurrency.toUpperCase())
        .toList();

    // TODO (Azwar - REST API): ganti placeholder ini dengan FutureBuilder yang
    // memanggil service kurs open.er-api.com (GET), satu operasi tulis
    // (POST simulasi), serta penanganan loading, error, kosong, dan timeout.
    // Gunakan prefsService.saveCachedRates / getCachedRatesJson sebagai cache offline.
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Card(
          color: colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Icon(
                  Icons.currency_exchange_rounded,
                  size: 36,
                  color: colorScheme.onPrimaryContainer,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mata Uang Default',
                        style: textTheme.labelLarge?.copyWith(
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        defaultCurrency.toUpperCase(),
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      if (cachedUpdatedAt != null &&
                          cachedUpdatedAt.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Cache kurs terakhir: $cachedUpdatedAt',
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.cloud_queue_rounded, color: colorScheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Menunggu Integrasi REST API',
                        style: textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Halaman ini disiapkan sebagai tempat tampilan kurs mata uang '
                  'dan konversi transaksi asing dari endpoint open.er-api.com '
                  '(dikerjakan pada Tahap 2 / Estafet Azwar).',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                Text('Daftar mata uang acuan:', style: textTheme.labelLarge),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: targetCodes
                      .map((code) => Chip(label: Text(code)))
                      .toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: Icon(
              Icons.offline_pin_rounded,
              color: colorScheme.primary,
            ),
            title: const Text('Kesiapan Cache Offline'),
            subtitle: const Text(
              'PrefsService sudah menyediakan key cached_rates_json dan '
              'cached_rates_updated_at agar kurs terakhir tetap terbaca saat offline.',
            ),
          ),
        ),
      ],
    );
  }
}