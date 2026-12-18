import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/currency_rates.dart';
import '../models/monthly_report.dart';
import '../services/currency_api_service.dart';
import '../state/auth_state.dart';
import '../state/currency_state.dart';
import '../state/settings_state.dart';
import '../state/transaction_state.dart';
import 'app_ui_helpers.dart';

/// Halaman Kurs Mata Uang: GET kurs dari open.er-api.com (FutureBuilder dengan
/// kondisi loading, error, kosong, timeout) dan simulasi POST laporan bulanan.
class CurrencyPage extends StatefulWidget {
  const CurrencyPage({super.key});

  @override
  State<CurrencyPage> createState() => _CurrencyPageState();
}

class _CurrencyPageState extends State<CurrencyPage> {
  static const List<String> _referenceCurrencies = [
    'USD',
    'SGD',
    'EUR',
    'MYR',
    'JPY',
    'GBP',
    'IDR',
  ];

  String? _baseCurrency;
  late Future<CurrencyRates> _ratesFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final baseCurrency = context.watch<SettingsState>().defaultCurrency;
    if (_baseCurrency != baseCurrency) {
      _baseCurrency = baseCurrency;
      _ratesFuture = context.read<CurrencyState>().fetchRates(
        baseCurrency: baseCurrency,
      );
    }
  }

  void _reloadRates() {
    final baseCurrency = _baseCurrency ?? 'IDR';
    setState(() {
      _ratesFuture = context.read<CurrencyState>().fetchRates(
        baseCurrency: baseCurrency,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final baseCurrency = (_baseCurrency ?? 'IDR').toUpperCase();
    final targetCodes = _referenceCurrencies
        .where((code) => code != baseCurrency)
        .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        const _CurrencyHeaderCard(),
        const SizedBox(height: 12),
        FutureBuilder<CurrencyRates>(
          future: _ratesFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return _buildLoadingCard(context);
            }

            if (snapshot.hasError) {
              return _buildErrorCard(context, snapshot.error);
            }

            final rates = snapshot.data;
            if (rates == null || rates.rates.isEmpty) {
              return _buildEmptyCard(context);
            }

            final visibleCodes = targetCodes
                .where((code) => rates.convertToBase(1, code) != null)
                .toList(growable: false);
            if (visibleCodes.isEmpty) {
              return _buildEmptyCard(context);
            }

            return _buildSuccessContent(context, rates, visibleCodes);
          },
        ),
      ],
    );
  }

  Widget _buildLoadingCard(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            Text(
              'Memuat kurs mata uang terbaru...',
              style: textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorCard(BuildContext context, Object? error) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isTimeout = error is ApiException && error.isTimeout;
    final message = error is ApiException
        ? error.message
        : 'Terjadi kesalahan saat memuat data kurs.';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              isTimeout ? Icons.timer_off_rounded : Icons.error_outline_rounded,
              size: 48,
              color: colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(
              isTimeout ? 'Koneksi Melebihi Batas Waktu' : 'Gagal Memuat Kurs',
              style: textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _reloadRates,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyCard(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 48,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              'Data Kurs Kosong',
              style: textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Tidak ada kurs yang tersedia untuk mata uang yang dipilih.',
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _reloadRates,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccessContent(
    BuildContext context,
    CurrencyRates rates,
    List<String> visibleCodes,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: ListTile(
            leading: Icon(
              Icons.currency_exchange_rounded,
              color: colorScheme.primary,
            ),
            title: Text('Kurs terhadap ${rates.baseCode}'),
            subtitle: Text('Pembaruan server: ${rates.lastUpdateUtc}'),
            trailing: IconButton(
              tooltip: 'Muat ulang kurs',
              onPressed: _reloadRates,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
        ),
        const SizedBox(height: 8),
        ...visibleCodes.map((code) {
          final converted = rates.convertToBase(1, code)!;
          return Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: colorScheme.primaryContainer,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text(
                      code,
                      style: textTheme.labelLarge?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              title: Text('1 $code ke ${rates.baseCode}'),
              subtitle: Text(
                AppUiHelpers.formatCurrency(
                  converted,
                  currency: rates.baseCode,
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 12),
        const _ReportPanel(),
        const SizedBox(height: 8),
        Text(
          'Kurs diambil dari open.er-api.com (GET). Tombol laporan mengirim '
          'POST simulasi ke JSONPlaceholder.',
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _CurrencyHeaderCard extends StatelessWidget {
  const _CurrencyHeaderCard();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final defaultCurrency = context.select<SettingsState, String>(
      (settings) => settings.defaultCurrency,
    );
    final cachedUpdatedAt = context.select<CurrencyState, String?>(
      (state) => state.cachedUpdatedAt,
    );

    return Card(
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
                  if (cachedUpdatedAt != null && cachedUpdatedAt.isNotEmpty) ...[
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
    );
  }
}

/// Panel simulasi operasi tulis REST API (POST) yang mengonsumsi status dari
/// [CurrencyState] menggunakan Consumer.
class _ReportPanel extends StatelessWidget {
  const _ReportPanel();

  Future<void> _sendReport(BuildContext context) async {
    final finance = context.read<TransactionState>();
    final userEmail = context.read<AuthState>().userEmail ?? 'demo-user';
    final currency = context.read<SettingsState>().defaultCurrency;

    final report = MonthlyReport(
      userId: userEmail,
      month: finance.monthKey,
      totalIncome: finance.totalIncome,
      totalExpense: finance.totalExpense,
      currency: currency,
      note: 'Simulasi laporan bulanan dari AmbaJaya Wallet',
    );

    final currencyState = context.read<CurrencyState>();
    final sent = await currencyState.sendMonthlyReport(report);
    if (!context.mounted) return;

    final isError = sent == null;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isError
              ? currencyState.reportErrorMessage ?? 'Gagal mengirim laporan.'
              : 'Simulasi laporan ${sent.month} terkirim '
                    '(ID respons: ${sent.id ?? '-'}).',
        ),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Consumer<CurrencyState>(
      builder: (context, currencyState, _) {
        final isSending = currencyState.isSendingReport;
        final reportError = currencyState.reportErrorMessage;
        final lastSentReport = currencyState.lastSentReport;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.send_rounded,
                      color: colorScheme.primary,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Simulasi Laporan Bulanan (POST)',
                        style: textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Mengirim ringkasan pemasukan dan pengeluaran bulan aktif ke '
                  'JSONPlaceholder sebagai simulasi operasi tulis REST API.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: isSending ? null : () => _sendReport(context),
                  icon: isSending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_upload_rounded),
                  label: Text(
                    isSending
                        ? 'Mengirim laporan...'
                        : 'Kirim Laporan Bulanan',
                  ),
                ),
                if (reportError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    reportError,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (lastSentReport != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Laporan bulan ${lastSentReport.month} terkirim '
                    '(ID respons: ${lastSentReport.id ?? '-'}).',
                    style: textTheme.bodySmall?.copyWith(
                      color: Colors.green.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
