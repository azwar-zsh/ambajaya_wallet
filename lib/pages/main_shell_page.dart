import 'package:material_ui/material_ui.dart';

/// Kerangka navigasi utama dengan BottomNavigationBar untuk 4 halaman inti.
class MainShellPage extends StatefulWidget {
  const MainShellPage({
    super.key,
    required this.userEmail,
    required this.onLogout,
  });

  final String userEmail;
  final VoidCallback onLogout;

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  int _selectedIndex = 0;

  static const List<String> _titles = [
    'Ringkasan',
    'Daftar Transaksi',
    'Anggaran Bulanan',
    'Kurs Mata Uang',
  ];

  static const List<BottomNavigationBarItem> _navItems = [
    BottomNavigationBarItem(
      icon: Icon(Icons.dashboard_rounded),
      label: 'Ringkasan',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.receipt_long_rounded),
      label: 'Transaksi',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.pie_chart_rounded),
      label: 'Anggaran',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.currency_exchange_rounded),
      label: 'Kurs',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _TabPlaceholder(
        icon: Icons.dashboard_rounded,
        title: 'Ringkasan Saldo',
        subtitle: 'Akan diisi halaman Ringkasan pada Tahap 3B.',
      ),
      _TabPlaceholder(
        icon: Icons.receipt_long_rounded,
        title: 'Daftar Transaksi',
        subtitle: 'Akan diisi halaman Transaksi & Detail pada Tahap 3B.',
      ),
      _TabPlaceholder(
        icon: Icons.pie_chart_rounded,
        title: 'Anggaran Bulanan',
        subtitle: 'Akan diisi halaman Anggaran pada Tahap 3C.',
      ),
      _TabPlaceholder(
        icon: Icons.currency_exchange_rounded,
        title: 'Kurs Mata Uang',
        subtitle: 'Akan diisi halaman Kurs (siap dihubungkan API oleh Azwar).',
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        actions: [
          IconButton(
            tooltip: 'Pengaturan',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Halaman Pengaturan disambungkan pada Tahap 3C.'),
                ),
              );
            },
            icon: const Icon(Icons.settings_rounded),
          ),
          IconButton(
            tooltip: 'Keluar (${widget.userEmail})',
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        type: BottomNavigationBarType.fixed,
        items: _navItems,
        onTap: (index) {
          setState(() => _selectedIndex = index);
        },
      ),
    );
  }
}

class _TabPlaceholder extends StatelessWidget {
  const _TabPlaceholder({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: colorScheme.primary),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}