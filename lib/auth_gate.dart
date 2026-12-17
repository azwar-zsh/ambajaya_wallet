import 'package:material_ui/material_ui.dart';

/// Widget gerbang autentikasi.
///
/// Tempatkan widget ini di atas halaman utama aplikasi. Widget ini
/// menentukan halaman mana yang ditampilkan berdasarkan status login
/// pengguna, misalnya:
///
/// - belum login  -> halaman login
/// - sedang login -> halaman beranda
///
/// TODO: hubungkan dengan `states/` (ChangeNotifier + Provider) dan
/// `services/` (API / Firebase / repository) sesuai kebutuhan aplikasi.
class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.isLoggedIn,
    required this.loginPage,
    required this.homePage,
  });

  /// Status autentikasi saat ini.
  ///
  /// TODO: ganti dengan nilai dari AuthState (Provider) di folder `states/`.
  final bool isLoggedIn;

  /// Halaman yang ditampilkan ketika pengguna belum login.
  final Widget loginPage;

  /// Halaman yang ditampilkan ketika pengguna sudah login.
  final Widget homePage;

  @override
  Widget build(BuildContext context) {
    return isLoggedIn ? homePage : loginPage;
  }
}
