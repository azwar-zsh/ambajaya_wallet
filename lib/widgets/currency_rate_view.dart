import 'package:material_ui/material_ui.dart';

import '../models/currency_rates.dart';
import '../models/monthly_report.dart';
import '../services/currency_api_service.dart';

/// Widget kurs mata uang dan simulasi kirim laporan bulanan berbasis FutureBuilder.
///
/// Menangani empat kondisi: loading, error, kosong, dan timeout.
class CurrencyRateView extends StatefulWidget {
  const CurrencyRateView({
    super.key,
    this.service,
    this.baseCurrency = 'IDR',
    this.targetCurrencies = const ['USD', 'SGD', 'EUR', 'MYR', 'JPY', 'GBP'],
  });

  final CurrencyApiService? service;
  final String baseCurrency;
  final List<String> targetCurrencies;

  @override
  State<CurrencyRateView> createState() => _CurrencyRateViewState();
}

class _CurrencyRateViewState extends State<CurrencyRateView> {
  late final CurrencyApiService _service;
  late final bool _ownsService;
  late Future<CurrencyRates> _ratesFuture;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CurrencyApiService();
    _ownsService = widget.service == null;
    // Future disimpan di initState agar tidak memanggil API ulang saat rebuild.
    _ratesFuture = _service.fetchRates(baseCurrency: widget.baseCurrency);
  }

  @override
  void dispose() {
    if (_ownsService) {
      _service.dispose();
    }
    super.dispose();
  }

  void _retryLoadRates() {
    setState(() {
      _ratesFuture = _service.fetchRates(baseCurrency: widget.baseCurrency);
    });
  }

  Future<void> _sendSampleReport() async {
    setState(() => _isSending = true);

    final now = DateTime.now();
    final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    // Data contoh sementara sebelum dihubungkan dengan AuthState & TransactionState.
    final sampleReport = MonthlyReport(
      userId: 'demo-user',
      month: month,
      totalIncome: 1500000,
      totalExpense: 925000,
      currency: widget.baseCurrency.toUpperCase(),
      note: 'Simulasi laporan bulanan dari AmbaJaya Wallet',
    );

    String message;
    var isError = false;

    try {
      final result = await _service.sendMonthlyReport(sampleReport);
      message =
          'Simulasi laporan ${result.month} terkirim (ID respons: ${result.id ?? '-'}).';
    } on ApiException catch (e) {
      isError = true;
      message = e.isTimeout ? 'Timeout: ${e.message}' : e.message;
    } catch (_) {
      isError = true;
      message = 'Gagal mengirim simulasi laporan bulanan.';
    }

    if (!mounted) return;
    setState(() => _isSending = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  String _formatAmount(double value, String currency) {
    final sign = value < 0 ? '-' : '';
    final fixed = value.abs().toStringAsFixed(2);
    final parts = fixed.split('.');
    final integerPart = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    final formatted = '$sign$integerPart,${parts[1]}';
    final code = currency.toUpperCase();
    return code == 'IDR' ? 'Rp$formatted' : '$formatted $code';
  }

  Widget _buildStatusState({
    required IconData icon,
    required String title,
    required String description,
    required VoidCallback onRetry,
    Color? iconColor,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: iconColor ?? colorScheme.primary),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CurrencyRates>(
      future: _ratesFuture,
      builder: (context, snapshot) {
        // 1. Kondisi Loading
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Memuat kurs mata uang terbaru...'),
                ],
              ),
            ),
          );
        }

        // 2. Kondisi Error & Timeout
        if (snapshot.hasError) {
          final error = snapshot.error;
          final isTimeout = error is ApiException && error.isTimeout;
          final message = error is ApiException
              ? error.message
              : 'Terjadi kesalahan saat memuat data kurs.';

          return _buildStatusState(
            icon: isTimeout
                ? Icons.timer_off_rounded
                : Icons.error_outline_rounded,
            iconColor: Theme.of(context).colorScheme.error,
            title: isTimeout ? 'Koneksi Melebihi Batas Waktu' : 'Gagal Memuat Kurs',
            description: message,
            onRetry: _retryLoadRates,
          );
        }

        // 3. Kondisi Data Kosong
        final rates = snapshot.data;
        final visibleCurrencies = rates == null
            ? const <String>[]
            : widget.targetCurrencies
                .where((code) => rates.convertToBase(1, code) != null)
                .toList();

        if (rates == null || rates.rates.isEmpty || visibleCurrencies.isEmpty) {
          return _buildStatusState(
            icon: Icons.inbox_outlined,
            title: 'Data Kurs Kosong',
            description:
                'Tidak ada kurs yang tersedia untuk mata uang yang dipilih.',
            onRetry: _retryLoadRates,
          );
        }

        // 4. Kondisi Data Berhasil Dimuat
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.currency_exchange_rounded),
                title: Text('Mata Uang Dasar: ${rates.baseCode}'),
                subtitle: Text('Pembaruan: ${rates.lastUpdateUtc}'),
                trailing: IconButton(
                  tooltip: 'Muat ulang kurs',
                  onPressed: _retryLoadRates,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ),
            ),
            const SizedBox(height: 8),
            ...visibleCurrencies.map((code) {
              final converted = rates.convertToBase(1, code)!;
              return Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  leading: CircleAvatar(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Text(code),
                      ),
                    ),
                  ),
                  title: Text('1 $code ke ${rates.baseCode}'),
                  subtitle: Text(_formatAmount(converted, rates.baseCode)),
                ),
              );
            }),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _isSending ? null : _sendSampleReport,
              icon: _isSending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(
                _isSending
                    ? 'Mengirim simulasi laporan...'
                    : 'Kirim Simulasi Laporan Bulanan (POST)',
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Tombol di atas melakukan simulasi request POST ke JSONPlaceholder.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
      },
    );
  }
}