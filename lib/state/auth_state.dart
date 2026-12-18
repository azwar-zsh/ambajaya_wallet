import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// State sesi pengguna yang terhubung ke Firebase Authentication.
///
/// Jika Firebase belum diinisialisasi (mis. pada widget test), state berjalan
/// dalam mode lokal sehingga [signIn] dan [signOut] lama tetap berfungsi.
class AuthState extends ChangeNotifier {
  AuthState({String? initialEmail, FirebaseAuth? auth})
      : _auth = auth ?? (Firebase.apps.isNotEmpty ? FirebaseAuth.instance : null) {
    final user = _auth?.currentUser;
    _userEmail = initialEmail ?? user?.email;
    _uid = user?.uid;
    _subscription = _auth?.authStateChanges().listen(_onAuthChanged);
  }

  final FirebaseAuth? _auth;
  StreamSubscription<User?>? _subscription;

  String? _userEmail;
  String? _uid;

  String? get userEmail => _userEmail;

  /// UID Firebase pengguna aktif (null bila belum masuk atau mode lokal).
  String? get uid => _uid;

  bool get isAuthenticated => _userEmail != null;

  void _onAuthChanged(User? user) {
    final email = user?.email;
    final id = user?.uid;
    if (email == _userEmail && id == _uid) return;
    _userEmail = email;
    _uid = id;
    notifyListeners();
  }

  /// Masuk lokal tanpa Firebase (dipakai saat mode lokal / pengujian).
  void signIn(String email) {
    final normalized = email.trim();
    if (normalized.isEmpty || normalized == _userEmail) return;
    _userEmail = normalized;
    notifyListeners();
  }

  /// Masuk dengan email dan kata sandi. Mengembalikan pesan error atau null.
  Future<String?> signInWithEmail(String email, String password) async {
    final auth = _auth;
    if (auth == null) {
      signIn(email);
      return null;
    }
    try {
      await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return null;
    } on FirebaseAuthException catch (e) {
      return _messageFor(e);
    } catch (_) {
      return 'Terjadi kesalahan. Coba lagi.';
    }
  }

  /// Mendaftar akun baru. Mengembalikan pesan error atau null bila berhasil.
  Future<String?> registerWithEmail(String email, String password) async {
    final auth = _auth;
    if (auth == null) {
      signIn(email);
      return null;
    }
    try {
      await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return null;
    } on FirebaseAuthException catch (e) {
      return _messageFor(e);
    } catch (_) {
      return 'Terjadi kesalahan. Coba lagi.';
    }
  }

  /// Menutup sesi aktif dan mengembalikan aplikasi ke LoginPage.
  Future<void> signOut() async {
    final auth = _auth;
    if (auth != null) {
      await auth.signOut();
      return;
    }
    if (_userEmail == null) return;
    _userEmail = null;
    notifyListeners();
  }

  String _messageFor(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau kata sandi salah.';
      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan.';
      case 'email-already-in-use':
        return 'Email sudah terdaftar. Silakan masuk.';
      case 'weak-password':
        return 'Kata sandi terlalu lemah. Gunakan minimal 6 karakter.';
      case 'network-request-failed':
        return 'Tidak ada koneksi internet.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.';
      case 'operation-not-allowed':
        return 'Metode Email/Password belum diaktifkan di Firebase Console.';
      default:
        return e.message ?? 'Autentikasi gagal (${e.code}).';
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}