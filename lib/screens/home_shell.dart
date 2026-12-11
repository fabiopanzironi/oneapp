import 'package:flutter/material.dart';
import '../main.dart';
import 'calendario_screen.dart';
import 'cards_screen.dart';
import 'dashboard_screen.dart';
import 'sync_lan_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  Future<void> _openDatabase() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const SyncLanScreen(),
      ),
    );
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(
        key: ValueKey('dash_${DateTime.now().microsecondsSinceEpoch}'),
        onOpenSync: _openDatabase,
      ),
      CalendarioScreen(
        key: ValueKey('cal_${DateTime.now().microsecondsSinceEpoch}'),
        onOpenDatabase: _openDatabase,
      ),
      const CardsScreen(),
    ];

    return Scaffold(
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        indicatorColor: kAppAccentSoft,
        backgroundColor: Colors.white,
        onDestinationSelected: (idx) => setState(() => _index = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Calendario',
          ),
          NavigationDestination(
            icon: Icon(Icons.credit_card_outlined),
            selectedIcon: Icon(Icons.credit_card),
            label: 'Card',
          ),
        ],
      ),
    );
  }
}
