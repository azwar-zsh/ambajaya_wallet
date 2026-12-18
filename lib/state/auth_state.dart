import 'package:flutter/foundation.dart';

/// State sesi pengguna aplikasi (sementara lokal, siap dihubungkan Firebase Auth).
class AuthState extends ChangeNotifier {
  AuthState({String? initialEmail}) : _userEmail = initialEmail;

  String? _userEmail;

  String? get userEmail => _userEmail;
  bool get isAuthenticated => _userEmail != null;

  /// Menandai pengguna sudah masuk. Validasi format dilakukan di LoginPage.
  void signIn(String email) {
    final normalized = email.trim();
    if (normalized.isEmpty || normalized == _userEmail) return;
    _userEmail = normalized;
    notifyListeners();
  }

  /// Menutup sesi aktif dan mengembalikan aplikasi ke LoginPage.
  void signOut() {
    if (_userEmail == null) return;
    _userEmail = null;
    notifyListeners();
  }
}
