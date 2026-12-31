import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../onboarding/intro_screen.dart';
import '../../services/settings/calendar_theme_settings.dart';
import '../../services/categories/category_service.dart';
import '../../services/database/database_helper.dart';
import '../../services/notifications/alarm_service.dart';
import '../../services/updates/update_prompt_service.dart';
import '../../services/messages/message_delivery.dart';
import '../../widgets/notifications/android_permissions_dialog.dart';
import '../../services/settings/navigation_settings.dart';
import '../tasklist/tasklist_screen.dart';
import '../calendario/calendario_screen.dart';
import '../cards/cards_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../backup/sync_lan_screen.dart';
import '../measurements/measurement_screen.dart';
import 'section_navigation.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  AppSection _selected = AppSection.dashboard;
  bool _categoriesOpen = false;
  final _messageDelivery = MessageDelivery();
  bool _checkingRemote = false;
  Timer? _messagePoll;
  final ValueNotifier<int> _dbRefreshNotifier = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NavigationSettings.instance.config.addListener(_onNavigationChanged);
    DatabaseHelper.instance.dbChangeNotifier.addListener(_onDatabaseChanged);
    NavigationSettings.instance.load().catchError((Object _) {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _startMessagePoll();
        _checkUpdateUnlessAlarm();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _startMessagePoll();
      _checkUpdateUnlessAlarm();
    } else {
      _messagePoll?.cancel();
      _messagePoll = null;
    }
  }

  void _startMessagePoll() {
    _messagePoll?.cancel();
    _messagePoll = Timer.periodic(MessageDelivery.pollInterval, (_) {
      if (mounted) _checkUpdateUnlessAlarm(checkUpdate: false);
    });
  }

  Future<bool> _canShowRemote() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(AinappIntroScreen.seenKey) != true) return false;
    if (!mounted ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        ModalRoute.of(context)?.isCurrent != true ||
        androidPermissionsDialogVisible) return false;
    return (await AlarmService.instance.pendingAndroidAlarms()).isEmpty &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true &&
        !androidPermissionsDialogVisible;
  }

  Future<void> _checkUpdateUnlessAlarm({bool checkUpdate = true}) async {
    if (_checkingRemote) return;
    _checkingRemote = true;
    try {
      if (!mounted ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
        return;
      await _messageDelivery.check(
        context,
        canShow: () async {
          final deadline = DateTime.now().add(const Duration(seconds: 20));
          while (mounted &&
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed &&
              DateTime.now().isBefore(deadline)) {
            if (await _canShowRemote()) return true;
            await Future<void>.delayed(const Duration(milliseconds: 400));
          }
          return false;
        },
      );
      if (checkUpdate && await _canShowRemote() && mounted)
        await UpdatePromptService.instance.checkAndShowIfAvailable(context);
    } finally {
      _checkingRemote = false;
    }
  }

  void _onDatabaseChanged() {
    if (mounted) _dbRefreshNotifier.value++;
  }

  void _onNavigationChanged() {
    if (!mounted) return;
    setState(() {
      if (!NavigationSettings.instance.config.value.enabled.contains(_selected))
        _selected = AppSection.dashboard;
    });
  }

  @override
  void dispose() {
    _messagePoll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    DatabaseHelper.instance.dbChangeNotifier.removeListener(_onDatabaseChanged);
    NavigationSettings.instance.config.removeListener(_onNavigationChanged);
    _dbRefreshNotifier.dispose();
    super.dispose();
  }

  Future<void> _openDatabase() async {
    await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const SyncLanScreen()));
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

  @override
  Widget build(BuildContext context) {
    final config = NavigationSettings.instance.config.value;
    final page = switch (_selected) {
      AppSection.dashboard => DashboardScreen(
          key: const ValueKey('dash_page'),
          onOpenSync: _openDatabase,
          onOpenCategories: _openCategorie,
          refreshNotifier: _dbRefreshNotifier,
        ),
      AppSection.calendario => CalendarioScreen(
          key: const ValueKey('cal_page'),
          onOpenDatabase: _openDatabase,
          refreshNotifier: _dbRefreshNotifier,
        ),
      AppSection.tasklist => const TasklistScreen(key: ValueKey('task_page')),
      AppSection.card => const CardsScreen(key: ValueKey('cards_page')),
      AppSection.documenti => const CardsScreen(
          key: ValueKey('documents_page'),
          documents: true,
        ),
      AppSection.misurazioni => const MeasurementsScreen(
          key: ValueKey('measurements_page'),
        ),
    };
    return Scaffold(
      body: page,
      bottomNavigationBar: ValueListenableBuilder<bool>(
        valueListenable: CalendarThemeSettings.dark,
        builder: (context, dark, _) {
          final isDark = _selected == AppSection.calendario && dark;
          final child = SectionNavigation(
            config: config,
            selected: _selected,
            onSelected: (section) {
              if (mounted) setState(() => _selected = section);
            },
          );
          return isDark
              ? Theme(
                  data: ThemeData(
                      useMaterial3: true,
                      colorScheme: ColorScheme.fromSeed(
                          seedColor: const Color(0xFF1565C0),
                          brightness: Brightness.dark,
                          surface: const Color(0xFF171819))),
                  child: child)
              : child;
        },
      ),
    );
  }
}
