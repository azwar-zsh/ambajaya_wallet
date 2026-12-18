import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/firestore_sync_service.dart';
import '../state/auth_state.dart';
import '../state/transaction_state.dart';

/// Menampilkan transaksi milik pengguna di Cloud Firestore secara realtime
/// menggunakan StreamBuilder.
class CloudTransactionsPage extends StatefulWidget {
  const CloudTransactionsPage({super.key});

  @override
  State<CloudTransactionsPage> createState() => _CloudTransactionsPageState();
}

class _CloudTransactionsPageState extends State<CloudTransactionsPage> {
  final FirestoreSyncService _service = FirestoreSyncService();
  String? _uid;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _stream;

  @override
  void initState() {
    super.initState();
    _uid = context.read<AuthState>().uid;
    final uid = _uid;
    if (uid != null) {
      _stream = _service.watchTransactions(uid);
    }
  }

  String _rupiah(num value) {
    final digits = value.round().abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return 'Rp $buffer';
  }

  String _formatDate(String? iso) {
    final date = DateTime.tryParse(iso ?? '');
    if (date == null) return '-';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _confirmDelete(String id) async {
    final uid = _uid;
    if (uid == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus dari Cloud?'),
        content: const Text(
          'Transaksi ini dihapus dari Firestore saja. '
          'Data di perangkat tidak ikut terhapus.',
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

    final messenger = ScaffoldMessenger.of(context);
    try {
      await _service.deleteTransaction(uid, id);
      messenger.showSnackBar(
        const SnackBar(content: Text('Transaksi dihapus dari Cloud.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Gagal menghapus: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final transactionState = context.read<TransactionState>();

    return Scaffold(
      appBar: AppBar(title: const Text('Data di Cloud')),
      body: SafeArea(
        child: _stream == null
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Masuk dengan akun Firebase terlebih dahulu.'),
                ),
              )
            : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _stream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Gagal memuat data cloud: ${snapshot.error}',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colorScheme.error,
                          ),
                        ),
                      ),
                    );
                  }
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final docs = snapshot.data?.docs ?? const [];
                  if (docs.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Belum ada transaksi di cloud. Unggah dari '
                          'Pengaturan > Status Sinkronisasi.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: docs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final data = doc.data();
                      final isIncome = data['type'] == 'income';
                      final amount = (data['amount'] as num?) ?? 0;
                      final note = (data['note'] as String?) ?? '';
                      final category = transactionState.categoryById(
                        data['category_id'] as String?,
                      );
                      final title = note.isNotEmpty
                          ? note
                          : (category?.name ?? 'Transaksi');
                      final color = isIncome
                          ? Colors.green.shade700
                          : colorScheme.error;

                      return Card(
                        child: ListTile(
                          leading: Icon(
                            isIncome
                                ? Icons.arrow_downward_rounded
                                : Icons.arrow_upward_rounded,
                            color: color,
                          ),
                          title: Text(title, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            '${category?.name ?? '-'} • '
                            '${_formatDate(data['date'] as String?)}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${isIncome ? '+' : '-'}${_rupiah(amount)}',
                                style: textTheme.labelLarge?.copyWith(
                                  color: color,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Hapus dari Cloud',
                                onPressed: () => _confirmDelete(doc.id),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
      ),
    );
  }
}