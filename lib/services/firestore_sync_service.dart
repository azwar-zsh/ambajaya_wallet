import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../storage/database_helper.dart';

/// Layanan sinkronisasi offline-first antara SQLite lokal dan Cloud Firestore.
///
/// Struktur data per pengguna:
///   users/{uid}/categories/{id}
///   users/{uid}/transactions/{id}
///   users/{uid}/budgets/{id}
class FirestoreSyncService {
  FirestoreSyncService({DatabaseHelper? database, FirebaseFirestore? firestore})
      : _db = database ?? DatabaseHelper.instance,
        _firestoreOverride = firestore;

  final DatabaseHelper _db;
  final FirebaseFirestore? _firestoreOverride;

  static const int _batchSize = 400;
  static const Duration _timeout = Duration(seconds: 20);

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _collection(
    String uid,
    String name,
  ) {
    return _firestore.collection('users').doc(uid).collection(name);
  }

  /// Mengunggah seluruh item berstatus 'pending' lalu menandainya 'synced'.
  /// Urutan: kategori, anggaran, transaksi. Mengembalikan jumlah item diunggah.
  Future<int> uploadPending(String uid) async {
    var uploaded = 0;

    final categories = await _db.getPendingCategories();
    uploaded += await _upload(
      items: categories,
      uid: uid,
      collection: 'categories',
      idOf: (item) => item.id,
      toMap: (item) => item.toMap(),
      markSynced: _db.markCategorySynced,
    );

    final budgets = await _db.getPendingBudgets();
    uploaded += await _upload(
      items: budgets,
      uid: uid,
      collection: 'budgets',
      idOf: (item) => item.id,
      toMap: (item) => item.toMap(),
      markSynced: _db.markBudgetSynced,
    );

    final transactions = await _db.getPendingTransactions();
    uploaded += await _upload(
      items: transactions,
      uid: uid,
      collection: 'transactions',
      idOf: (item) => item.id,
      toMap: (item) => item.toMap(),
      markSynced: _db.markTransactionSynced,
    );

    return uploaded;
  }

  Future<int> _upload<T>({
    required List<T> items,
    required String uid,
    required String collection,
    required String Function(T item) idOf,
    required Map<String, dynamic> Function(T item) toMap,
    required Future<int> Function(String id) markSynced,
  }) async {
    var done = 0;
    for (var start = 0; start < items.length; start += _batchSize) {
      final end = math.min(start + _batchSize, items.length);
      final chunk = items.sublist(start, end);

      final batch = _firestore.batch();
      for (final item in chunk) {
        batch.set(
          _collection(uid, collection).doc(idOf(item)),
          {...toMap(item), 'sync_status': 'synced'},
          SetOptions(merge: true),
        );
      }
      // Saat offline commit menunggu koneksi, jadi dibatasi dengan timeout.
      await batch.commit().timeout(_timeout);

      for (final item in chunk) {
        await markSynced(idOf(item));
      }
      done += chunk.length;
    }
    return done;
  }

  /// Stream realtime transaksi pengguna di Firestore (terbaru lebih dulu).
  Stream<QuerySnapshot<Map<String, dynamic>>> watchTransactions(String uid) {
    return _collection(uid, 'transactions')
        .orderBy('date', descending: true)
        .snapshots();
  }

  /// Menghapus satu transaksi dari Firestore (data lokal tidak ikut terhapus).
  Future<void> deleteTransaction(String uid, String id) {
    return _collection(uid, 'transactions').doc(id).delete().timeout(_timeout);
  }
}