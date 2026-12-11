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

  void _openDatabase() {
    setState(() => _index = 3);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(onOpenSync: _openDatabase),
      const CalendarioScreen(),
      const CardsScreen(),
      const SyncLanScreen(),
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
          NavigationDestination(
            icon: Icon(Icons.storage_outlined),
            selectedIcon: Icon(Icons.storage),
            label: 'Database',
          ),
        ],
      ),
    );
  }
}
