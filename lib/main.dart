import 'package:material_ui/material_ui.dart';

import 'auth_gate.dart';
import 'pages/app_ui_helpers.dart';
import 'storage/database_helper.dart';
import 'storage/prefs_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefsService = await PrefsService.init();
  runApp(AmbaJayaWalletApp(prefsService: prefsService));
}

/// Root widget AmbaJaya Wallet (KasKu).
class AmbaJayaWalletApp extends StatefulWidget {
  const AmbaJayaWalletApp({
    super.key,
    required this.prefsService,
    this.database,
  });

  final PrefsService prefsService;
  final DatabaseHelper? database;

  @override
  State<AmbaJayaWalletApp> createState() => _AmbaJayaWalletAppState();
}

class _AmbaJayaWalletAppState extends State<AmbaJayaWalletApp> {
  late ThemeMode _themeMode;
  late String _defaultCurrency;

  @override
  void initState() {
    super.initState();
    _themeMode = AppUiHelpers.themeModeFromString(
      widget.prefsService.getThemeMode(),
    );
    _defaultCurrency = widget.prefsService.getDefaultCurrency();
  }

  void _handleThemeModeChanged(ThemeMode mode) {
    setState(() => _themeMode = mode);
    widget.prefsService.setThemeMode(AppUiHelpers.themeModeToString(mode));
  }

  void _handleDefaultCurrencyChanged(String currencyCode) {
    setState(() => _defaultCurrency = currencyCode);
    widget.prefsService.setDefaultCurrency(currencyCode);
  }

  @override
  Widget build(BuildContext context) {
    // TODO (Azwar - Provider): bungkus MaterialApp di bawah ini dengan
    // MultiProvider (AuthState, TransactionState, BudgetState, SettingsState).
    return MaterialApp(
      title: 'AmbaJaya Wallet',
      debugShowCheckedModeBanner: false,
      theme: AppUiHelpers.buildLightTheme(),
      darkTheme: AppUiHelpers.buildDarkTheme(),
      themeMode: _themeMode,
      home: AuthGate(
        themeMode: _themeMode,
        defaultCurrency: _defaultCurrency,
        prefsService: widget.prefsService,
        database: widget.database,
        onThemeModeChanged: _handleThemeModeChanged,
        onDefaultCurrencyChanged: _handleDefaultCurrencyChanged,
      ),
    );
  }
}