import 'package:flutter/material.dart';
import '../main.dart';
import '../services/category_service.dart';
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

  Future<void> _openCategorie() async {
    await CategoryService.instance.showManageCategoriesDialog(
      context,
      onChanged: () async {
        if (!mounted) return;
        setState(() {});
      },
    );
  }

  Future<void> _mostraMenuAltro() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const Text(
                'Altre funzioni',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.storage, color: kAppPrimary),
                title: const Text('Database', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Backup, importazione e gestione archivio'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _openDatabase();
                },
              ),
              ListTile(
                leading: const Icon(Icons.folder_open, color: kAppPrimary),
                title: const Text('Categorie', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Crea, rinomina o elimina categorie'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _openCategorie();
                },
              ),
            ],
          ),
        ),
      ),
    );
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
        onDestinationSelected: (idx) {
          if (idx == 3) {
            _mostraMenuAltro();
            return;
          }
          setState(() => _index = idx);
        },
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
            icon: Icon(Icons.menu),
            selectedIcon: Icon(Icons.menu),
            label: 'Menu',
          ),
        ],
      ),
    );
  }
}
