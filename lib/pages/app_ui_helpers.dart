import 'package:material_ui/material_ui.dart';

import '../storage/prefs_service.dart';

/// Kumpulan helper tampilan (tema, format angka/tanggal, dan peta ikon).
class AppUiHelpers {
  const AppUiHelpers._();

  static const Color _seedColor = Color(0xFF0F766E);

  static const List<String> availableIconKeys = [
    'food',
    'transport',
    'housing',
    'study',
    'entertainment',
    'other',
    'allowance',
    'salary',
    'income_other',
  ];

  static const List<int> availableColorValues = [
    0xFFE53935,
    0xFF1E88E5,
    0xFF8E24AA,
    0xFFFB8C00,
    0xFFD81B60,
    0xFF607D8B,
    0xFF43A047,
    0xFF00897B,
    0xFF3949AB,
    0xFF6D4C41,
  ];

  static const List<String> _monthNames = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _shortMonthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static ThemeData buildLightTheme() {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _seedColor,
        brightness: Brightness.light,
      ),
      appBarTheme: const AppBarTheme(centerTitle: false),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    );
  }

  static ThemeData buildDarkTheme() {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _seedColor,
        brightness: Brightness.dark,
      ),
      appBarTheme: const AppBarTheme(centerTitle: false),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    );
  }

  static ThemeMode themeModeFromString(String value) {
    switch (value) {
      case PrefsService.themeLight:
        return ThemeMode.light;
      case PrefsService.themeDark:
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String themeModeToString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return PrefsService.themeLight;
      case ThemeMode.dark:
        return PrefsService.themeDark;
      case ThemeMode.system:
        return PrefsService.themeSystem;
    }
  }

  static IconData categoryIcon(String iconKey) {
    switch (iconKey) {
      case 'food':
        return Icons.restaurant_rounded;
      case 'transport':
        return Icons.directions_bus_rounded;
      case 'housing':
        return Icons.home_rounded;
      case 'study':
        return Icons.school_rounded;
      case 'entertainment':
        return Icons.subscriptions_rounded;
      case 'other':
        return Icons.category_rounded;
      case 'allowance':
        return Icons.account_balance_wallet_rounded;
      case 'salary':
        return Icons.payments_rounded;
      case 'income_other':
        return Icons.savings_rounded;
      default:
        return Icons.label_rounded;
    }
  }

  /// Format nominal mata uang (contoh: Rp1.500.000 atau 12,50 USD).
  static String formatCurrency(double amount, {String currency = 'IDR'}) {
    final isNegative = amount < 0;
    final code = currency.trim().toUpperCase();
    final decimals = code == 'IDR' ? 0 : 2;
    final fixed = amount.abs().toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final integerPart = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    final sign = isNegative ? '-' : '';
    if (code == 'IDR') {
      return '${sign}Rp$integerPart';
    }
    return '$sign$integerPart,${parts[1]} $code';
  }

  /// Kunci bulan format 'YYYY-MM'.
  static String currentMonthKey([DateTime? date]) {
    final d = date ?? DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}';
  }

  /// Menggeser kunci bulan 'YYYY-MM' sebanyak [offset] bulan.
  static String shiftMonthKey(String monthKey, int offset) {
    final parts = monthKey.split('-');
    final now = DateTime.now();
    final year = parts.length == 2 ? (int.tryParse(parts[0]) ?? now.year) : now.year;
    final month = parts.length == 2 ? (int.tryParse(parts[1]) ?? now.month) : now.month;
    final shifted = DateTime(year, month + offset, 1);
    return currentMonthKey(shifted);
  }

  /// Format '2026-12' menjadi 'Desember 2026'.
  static String formatMonthLabel(String monthKey) {
    final parts = monthKey.split('-');
    if (parts.length != 2) return monthKey;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    if (year == null || month == null || month < 1 || month > 12) {
      return monthKey;
    }
    return '${_monthNames[month - 1]} $year';
  }

  /// Format tanggal menjadi '18 Des 2026'.
  static String formatShortDate(DateTime date) {
    return '${date.day} ${_shortMonthNames[date.month - 1]} ${date.year}';
  }
}