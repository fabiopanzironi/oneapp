import 'package:flutter/material.dart';
import '../../app/app_colors.dart';
import '../../services/categories/category_service.dart';
import '../../services/notifications/alarm_service.dart';
import '../../services/registration/registration_service.dart';
import '../../services/updates/update_prompt_service.dart';
import '../../widgets/account/registration_unlock_dialog.dart';
import '../../services/settings/navigation_settings.dart';
import '../tasklist/tasklist_screen.dart';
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
  AppSection _selected = AppSection.dashboard;
  bool _categoriesOpen = false;
  final ValueNotifier<int> _dbRefreshNotifier = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NavigationSettings.instance.config.addListener(_onNavigationChanged);
    NavigationSettings.instance.load().catchError((Object _) {});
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

  void _onNavigationChanged() {
    if (!mounted) return;
    setState(() {
      if (!NavigationSettings.instance.config.value.enabled.contains(_selected)) _selected = AppSection.dashboard;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    NavigationSettings.instance.config.removeListener(_onNavigationChanged);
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
    final visible = NavigationSettings.instance.config.value.visible;
    final page = switch (_selected) {
      AppSection.dashboard => DashboardScreen(key: const ValueKey('dash_page'), onOpenSync: _openDatabase, onOpenRegistration: _openRegistration, onOpenCategories: _openCategorie, refreshNotifier: _dbRefreshNotifier),
      AppSection.calendario => CalendarioScreen(key: const ValueKey('cal_page'), onOpenDatabase: _openDatabase, refreshNotifier: _dbRefreshNotifier),
      AppSection.tasklist => const TasklistScreen(key: ValueKey('task_page')),
      AppSection.card => const CardsScreen(key: ValueKey('cards_page')),
    };
    return Scaffold(
      body: page,
      bottomNavigationBar: visible.length == 1 ? Material(color: Colors.white, child: SafeArea(top:false, child: SizedBox(height: 72, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Container(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4), decoration: BoxDecoration(color: kAppAccentSoft, borderRadius: BorderRadius.circular(20)), child: const Icon(Icons.dashboard_outlined)), const Text('Dashboard', style: TextStyle(fontSize:12))])))) : NavigationBar(
        selectedIndex: visible.indexOf(_selected), indicatorColor: kAppAccentSoft, backgroundColor: Colors.white,
        onDestinationSelected: (index) => setState(() => _selected = visible[index]),
        destinations: [for (final section in visible) NavigationDestination(icon: Icon(section.icon), label: section.label)],
      ),
    );
  }
}
