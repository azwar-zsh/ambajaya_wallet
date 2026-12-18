import 'package:material_ui/material_ui.dart';

import 'pages/login_page.dart';
import 'pages/main_shell_page.dart';
import 'storage/database_helper.dart';
import 'storage/prefs_service.dart';

/// Gerbang autentikasi yang menampilkan LoginPage atau MainShellPage.
///
/// Sementara memakai state lokal; nanti dihubungkan ke FirebaseAuth
/// (StreamBuilder) pada tahap integrasi cloud.
class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.themeMode,
    required this.defaultCurrency,
    required this.onThemeModeChanged,
    required this.onDefaultCurrencyChanged,
    this.prefsService,
    this.database,
  });

  final ThemeMode themeMode;
  final String defaultCurrency;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<String> onDefaultCurrencyChanged;
  final PrefsService? prefsService;
  final DatabaseHelper? database;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  // TODO (Rendi - Firebase Auth): ganti state email lokal ini dengan
  // StreamBuilder yang memantau FirebaseAuth.instance.authStateChanges().
  // TODO (Azwar - Provider): sinkronkan sesi pengguna melalui AuthState.
  String? _userEmail;

  @override
  Widget build(BuildContext context) {
    final email = _userEmail;
    if (email == null) {
      return LoginPage(
        onAuthenticated: (authenticatedEmail) {
          setState(() => _userEmail = authenticatedEmail);
        },
      );
    }

    return MainShellPage(
      userEmail: email,
      themeMode: widget.themeMode,
      defaultCurrency: widget.defaultCurrency,
      prefsService: widget.prefsService,
      database: widget.database,
      onThemeModeChanged: widget.onThemeModeChanged,
      onDefaultCurrencyChanged: widget.onDefaultCurrencyChanged,
      onLogout: () {
        setState(() => _userEmail = null);
      },
    );
  }
}