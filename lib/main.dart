import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'auth_gate.dart';
import 'firebase_options.dart';
import 'pages/app_ui_helpers.dart';
import 'services/currency_api_service.dart';
import 'services/fcm_service.dart';
import 'state/auth_state.dart';
import 'state/budget_state.dart';
import 'state/currency_state.dart';
import 'state/settings_state.dart';
import 'state/transaction_state.dart';
import 'storage/database_helper.dart';
import 'storage/prefs_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Inisialisasi Firebase harus sebelum runApp.
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // Handler FCM untuk kondisi background/terminated (harus top-level).
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  final prefsService = await PrefsService.init();
  runApp(AmbaJayaWalletApp(prefsService: prefsService));

  // Dijalankan setelah runApp agar dialog izin tidak menahan tampilan awal.
  unawaited(FcmService.instance.init());
}

/// Root widget AmbaJaya Wallet (KasKu).
///
/// Seluruh ChangeNotifier didaftarkan pada MultiProvider di atas MaterialApp
/// sehingga state dapat diakses dari semua halaman.
class AmbaJayaWalletApp extends StatelessWidget {
  const AmbaJayaWalletApp({
    super.key,
    required this.prefsService,
    this.database,
    this.currencyApiService,
  });

  final PrefsService prefsService;
  final DatabaseHelper? database;
  final CurrencyApiService? currencyApiService;

  @override
  Widget build(BuildContext context) {
    final db = database ?? DatabaseHelper.instance;

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthState()),
        ChangeNotifierProvider(
          create: (_) => SettingsState(prefsService),
        ),
        ChangeNotifierProvider(
          create: (_) => TransactionState(database: db)..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => BudgetState(database: db)..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => CurrencyState(
            apiService: currencyApiService,
            prefsService: prefsService,
          ),
        ),
      ],
      child: const _AmbaJayaMaterialApp(),
    );
  }
}

class _AmbaJayaMaterialApp extends StatelessWidget {
  const _AmbaJayaMaterialApp();

  @override
  Widget build(BuildContext context) {
    // select: MaterialApp hanya dibangun ulang saat themeMode berubah.
    final themeMode = context.select<SettingsState, ThemeMode>(
      (settings) => settings.themeMode,
    );

    return MaterialApp(
      title: 'AmbaJaya Wallet',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: rootMessengerKey,
      theme: AppUiHelpers.buildLightTheme(),
      darkTheme: AppUiHelpers.buildDarkTheme(),
      themeMode: themeMode,
      home: const AuthGate(),
    );
  }
}