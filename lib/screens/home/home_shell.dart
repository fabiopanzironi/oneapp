import 'package:flutter/material.dart';
import '../../app/app_colors.dart';
import '../../services/categories/category_service.dart';
import '../../services/notifications/alarm_service.dart';
import '../../services/registration/registration_service.dart';
import '../../services/updates/update_prompt_service.dart';
import '../../widgets/account/registration_unlock_dialog.dart';
import '../../services/settings/unofficial_features_service.dart';
import '../calendario/calendario_screen.dart';
import '../cards/cards_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../backup/sync_lan_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;
  bool _unofficialEnabled = false;
  bool _categoriesOpen = false;
  final ValueNotifier<int> _dbRefreshNotifier = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _unofficialEnabled = UnofficialFeaturesService.instance.isEnabled;
    UnofficialFeaturesService.instance.enabledNotifier.addListener(_onUnofficialChanged);
    _initUnofficialSetting();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkUpdateUnlessAlarm();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _checkUpdateUnlessAlarm();
    }
  }

  Future<void> _checkUpdateUnlessAlarm() async {
    if ((await AlarmService.instance.pendingAndroidAlarms()).isNotEmpty || !mounted) return;
    await UpdatePromptService.instance.checkAndShowIfAvailable(context);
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
    WidgetsBinding.instance.removeObserver(this);
    UnofficialFeaturesService.instance.enabledNotifier.removeListener(_onUnofficialChanged);
    _dbRefreshNotifier.dispose();
    super.dispose();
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
    if (_categoriesOpen) return;
    setState(() => _categoriesOpen = true);
    try {
      await CategoryService.instance.showManageCategoriesDialog(context);
    } finally {
      if (mounted) {
        _dbRefreshNotifier.value++;
        setState(() => _categoriesOpen = false);
      }
    }
  }

  Future<void> _openRegistration() async {
    if (!mounted || RegistrationService.instance.isRegistered) return;
    final registrato = await showRegistrationUnlockDialog(context);
    if (!mounted) return;
    if (registrato) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Registrazione completata. Account Ainapp attivo!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      DashboardScreen(
        key: const ValueKey('dash_page'),
        onOpenSync: _openDatabase,
        onOpenRegistration: _openRegistration,
        refreshNotifier: _dbRefreshNotifier,
      ),
      CalendarioScreen(
        key: const ValueKey('cal_page'),
        onOpenDatabase: _openDatabase,
        refreshNotifier: _dbRefreshNotifier,
      ),
      if (_unofficialEnabled)
        const CardsScreen(
          key: ValueKey('cards_page'),
        ),
    ];

    final safeIndex = _index < pages.length ? _index : 0;
    const categoriesDestinationIndex = 2;
    final selectedDestination = _categoriesOpen
        ? categoriesDestinationIndex
        : (safeIndex == 2 ? 3 : safeIndex);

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
      const NavigationDestination(
        icon: Icon(Icons.folder_outlined),
        selectedIcon: Icon(Icons.folder),
        label: 'Categorie',
      ),
      if (_unofficialEnabled)
        const NavigationDestination(
          icon: Icon(Icons.credit_card_outlined),
          selectedIcon: Icon(Icons.credit_card),
          label: 'Card',
        ),
    ];

    return Scaffold(
      body: pages[safeIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedDestination,
        indicatorColor: kAppAccentSoft,
        backgroundColor: Colors.white,
        onDestinationSelected: (idx) {
          if (idx == categoriesDestinationIndex) {
            _openCategorie();
            return;
          }
          setState(() => _index = idx == 3 ? 2 : idx);
        },
        destinations: destinations,
      ),
    );
  }
}
