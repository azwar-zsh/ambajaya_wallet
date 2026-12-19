import 'dart:async';
// ignore_for_file: deprecated_member_use
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../firebase_options.dart';

/// Kunci global agar banner notifikasi bisa tampil dari luar widget tree.
/// Dipasang pada MaterialApp.scaffoldMessengerKey di main.dart.
final GlobalKey<ScaffoldMessengerState> rootMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// Handler pesan saat aplikasi di background atau terminated.
///
/// Wajib fungsi top-level dan diberi anotasi vm:entry-point. Pesan bertipe
/// "notification" otomatis ditampilkan oleh sistem Android, sedangkan pesan
/// bertipe "data" dapat diproses di sini.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  debugPrint('FCM background: ${message.messageId}');
}

/// Layanan Firebase Cloud Messaging: izin, token, dan penerimaan pesan.
class FcmService {
  FcmService._();

  static final FcmService instance = FcmService._();

  bool _initialized = false;
  String? _token;

  /// Token FCM perangkat ini (null bila belum didapat atau izin ditolak).
  String? get token => _token;

  /// Dipanggil sekali setelah runApp. Aman dipanggil berulang.
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final messaging = FirebaseMessaging.instance;

      // Android 13+ menampilkan dialog izin POST_NOTIFICATIONS.
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint('FCM izin: ${settings.authorizationStatus.name}');

      _token = await messaging.getToken();
      debugPrint('FCM token: $_token');

      // Simpan token saat pengguna masuk (juga bila sudah masuk sejak awal).
      FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user != null) _saveToken(user.uid);
      });

      // Token bisa berganti sewaktu-waktu.
      messaging.onTokenRefresh.listen((newToken) {
        _token = newToken;
        debugPrint('FCM token diperbarui: $newToken');
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null) _saveToken(uid);
      });

      // Foreground: aplikasi sedang terbuka.
      FirebaseMessaging.onMessage.listen(_onForegroundMessage);

      // Background: notifikasi diketuk saat aplikasi di latar belakang.
      FirebaseMessaging.onMessageOpenedApp.listen(_onOpenedFromNotification);

      // Terminated: aplikasi dibuka dari notifikasi saat benar-benar tertutup.
      final initial = await messaging.getInitialMessage();
      if (initial != null) _onOpenedFromNotification(initial);
    } catch (e) {
      debugPrint('FCM init gagal: $e');
    }
  }

  /// Menyimpan token ke users/{uid}/devices/{token} di Firestore.
  Future<void> _saveToken(String uid) async {
    final token = _token;
    if (token == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('devices')
          .doc(token)
          .set({
            'token': token,
            'platform': defaultTargetPlatform.name,
            'updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Gagal menyimpan token FCM: $e');
    }
  }

  void _onForegroundMessage(RemoteMessage message) {
    debugPrint('FCM foreground: ${message.messageId}');
    final title = message.notification?.title ?? 'Notifikasi baru';
    final body = message.notification?.body ?? '';
    _showBanner(body.isEmpty ? title : '$title\n$body');
  }

  void _onOpenedFromNotification(RemoteMessage message) {
    debugPrint('FCM dibuka dari notifikasi: ${message.messageId}');
    final title = message.notification?.title ?? 'Notifikasi';
    _showBanner('Dibuka dari notifikasi: $title');
  }

  void _showBanner(String text) {
    // Dijadwalkan setelah frame agar aman saat aplikasi baru saja dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final messenger = rootMessengerKey.currentState;
      if (messenger == null) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(text),
            duration: const Duration(seconds: 6),
            behavior: SnackBarBehavior.floating,
          ),
        );
    });
  }
}