import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:ambajaya_wallet/pages/login_page.dart';
import 'package:ambajaya_wallet/state/auth_state.dart';

Widget _buildLoginHarness(AuthState authState) {
  return ChangeNotifierProvider<AuthState>.value(
    value: authState,
    child: const MaterialApp(home: LoginPage()),
  );
}

void main() {
  testWidgets('LoginPage memperbarui AuthState setelah login valid', (
    WidgetTester tester,
  ) async {
    final authState = AuthState();
    await tester.pumpWidget(_buildLoginHarness(authState));

    expect(find.text('Masuk ke Akun'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField).at(0),
      'mahasiswa@kampus.ac.id',
    );
    await tester.enterText(find.byType(TextField).at(1), 'rahasia123');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pump();

    expect(authState.isAuthenticated, isTrue);
    expect(authState.userEmail, 'mahasiswa@kampus.ac.id');
  });

  testWidgets('LoginPage menampilkan validasi email, sandi, dan konfirmasi', (
    WidgetTester tester,
  ) async {
    final authState = AuthState();
    await tester.pumpWidget(_buildLoginHarness(authState));

    await tester.enterText(find.byType(TextField).at(0), 'bukan-email');
    await tester.enterText(find.byType(TextField).at(1), '123');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pump();

    expect(find.text('Masukkan alamat email yang valid.'), findsOneWidget);
    expect(find.text('Kata sandi minimal 6 karakter.'), findsOneWidget);
    expect(authState.isAuthenticated, isFalse);

    await tester.tap(find.text('Belum punya akun? Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('Buat Akun Baru'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(3));

    await tester.enterText(
      find.byType(TextField).at(0),
      'mahasiswa@kampus.ac.id',
    );
    await tester.enterText(find.byType(TextField).at(1), 'rahasia123');
    await tester.enterText(find.byType(TextField).at(2), 'berbeda123');
    await tester.tap(find.widgetWithText(FilledButton, 'Daftar'));
    await tester.pump();

    expect(find.text('Konfirmasi kata sandi tidak cocok.'), findsOneWidget);
    expect(authState.isAuthenticated, isFalse);
  });
}
