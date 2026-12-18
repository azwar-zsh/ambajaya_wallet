import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'pages/login_page.dart';
import 'pages/main_shell_page.dart';
import 'state/auth_state.dart';

/// Gerbang autentikasi yang menampilkan LoginPage atau MainShellPage
/// berdasarkan state sesi di [AuthState].
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    // select: AuthGate hanya rebuild saat status email pengguna berubah.
    final userEmail = context.select<AuthState, String?>(
      (auth) => auth.userEmail,
    );

    if (userEmail == null) {
      return const LoginPage();
    }

    return const MainShellPage();
  }
}
