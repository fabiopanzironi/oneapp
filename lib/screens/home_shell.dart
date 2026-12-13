import 'package:flutter/material.dart';
import '../main.dart';
import '../services/category_service.dart';
import '../services/unofficial_features_service.dart';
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
  bool _unofficialEnabled = false;
  final ValueNotifier<int> _dbRefreshNotifier = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _unofficialEnabled = UnofficialFeaturesService.instance.isEnabled;
    UnofficialFeaturesService.instance.enabledNotifier.addListener(_onUnofficialChanged);
    _initUnofficialSetting();
  }

  Future<void> _initUnofficialSetting() async {
    final enabled = await UnofficialFeaturesService.instance.load();
    if (!mounted) return;
    setState(() {
      _unofficialEnabled = enabled;
      if (!_unofficialEnabled && _index > 1) {
        _index = 0;
      }
    });
  }

  void _onUnofficialChanged() {
    if (!mounted) return;
    final enabled = UnofficialFeaturesService.instance.isEnabled;
    setState(() {
      _unofficialEnabled = enabled;
      if (!_unofficialEnabled && _index > 1) {
        _index = 0;
      }
    });
  }

  @override
  void dispose() {
    UnofficialFeaturesService.instance.enabledNotifier.removeListener(_onUnofficialChanged);
    _dbRefreshNotifier.dispose();
    super.dispose();
  }

  Future<void> _handleUnofficialTogglePrompt() async {
    final currentlyEnabled = UnofficialFeaturesService.instance.isEnabled;

    if (!currentlyEnabled) {
      final confirmEnable = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Funzionalità OneApp non ufficiali'),
          content: const Text(
            'È stato richiesto di attivare tutte le funzionalità di OneApp non ufficiali (inclusa la sezione Card). Vuoi attivarle da ora in poi?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Annulla'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Attiva'),
            ),
          ],
        ),
      );
      if (confirmEnable == true) {
        await UnofficialFeaturesService.instance.setEnabled(true);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Funzionalità OneApp non ufficiali attivate.'),
          ),
        );
      }
    } else {
      final confirmHide = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Nascondi funzionalità non ufficiali'),
          content: const Text(
            'Vuoi nascondere le funzionalità non ufficiali di OneApp (inclusa la sezione Card)?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Mantieni attive'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Nascondi'),
            ),
          ],
        ),
      );
      if (confirmHide == true) {
        await UnofficialFeaturesService.instance.setEnabled(false);
        if (!mounted) return;
        setState(() {
          if (_index > 1) _index = 0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Funzionalità OneApp non ufficiali nascoste.'),
          ),
        );
      }
    }
  }

  Future<void> _openDatabase() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const SyncLanScreen(),
      ),
    );
    if (!mounted) return;
    _dbRefreshNotifier.value++;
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
                subtitle: const Text('Crea, gestisci o elimina categorie'),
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
    final pages = <Widget>[
      DashboardScreen(
        key: const ValueKey('dash_page'),
        onOpenSync: _openDatabase,
        refreshNotifier: _dbRefreshNotifier,
      ),
      CalendarioScreen(
        key: const ValueKey('cal_page'),
        onOpenDatabase: _openDatabase,
      ),
      if (_unofficialEnabled)
        const CardsScreen(
          key: ValueKey('cards_page'),
        ),
    ];

    final safeIndex = _index < pages.length ? _index : 0;
    final menuDestinationIndex = _unofficialEnabled ? 3 : 2;

    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.dashboard_outlined),
        selectedIcon: Icon(Icons.dashboard),
        label: 'Dashboard',
      ),
      const NavigationDestination(
        icon: Icon(Icons.calendar_month_outlined),
        selectedIcon: Icon(Icons.calendar_month),
        label: 'Calendario',
      ),
      if (_unofficialEnabled)
        const NavigationDestination(
          icon: Icon(Icons.credit_card_outlined),
          selectedIcon: Icon(Icons.credit_card),
          label: 'Card',
        ),
      const NavigationDestination(
        icon: Icon(Icons.menu),
        selectedIcon: Icon(Icons.menu),
        label: 'Menu',
      ),
    ];

    return Scaffold(
      body: pages[safeIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        indicatorColor: kAppAccentSoft,
        backgroundColor: Colors.white,
        onDestinationSelected: (idx) {
          if (idx == menuDestinationIndex) {
            _mostraMenuAltro();
            return;
          }
          setState(() => _index = idx);
        },
        destinations: destinations,
      ),
    );
  }
}
