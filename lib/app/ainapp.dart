import 'dart:async';
import 'package:flutter/material.dart';
import '../screens/home/home_shell.dart';
import '../services/notifications/alarm_service.dart';
import '../widgets/notifications/android_permissions_dialog.dart';
import '../widgets/notifications/activity_alarm_dialog.dart';
import 'app_colors.dart';

class Ainapp extends StatefulWidget {
  const Ainapp({super.key});

  @override
  State<Ainapp> createState() => _AinappState();
}

class _AinappState extends State<Ainapp> with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  Timer? _alarmPoll;
  bool _dialogOpen = false;
  bool _checking = false;
  bool _checkingPermissions = false;
  bool _permissionPromptOffered = false;

  Future<void> _checkPermissions() async {
    if (!AlarmService.instance.isAndroid || !mounted || _checkingPermissions ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _checkingPermissions = true;
    try {
      final status = await AlarmService.instance.androidStatus();
      if (!mounted || androidAlertsReady(status) || _permissionPromptOffered ||
          _dialogOpen || androidPermissionsDialogVisible) {
        return;
      }
      final pending = await AlarmService.instance.pendingAndroidAlarms();
      final ctx = _navigatorKey.currentState?.overlay?.context;
      if (!mounted || pending.isNotEmpty || ctx == null || !ctx.mounted ||
          _dialogOpen || androidPermissionsDialogVisible ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      _permissionPromptOffered = true;
      await showAndroidAlertPermissionsDialog(ctx, initialStatus: status);
      await AlarmService.instance.syncAllAlarmsFromDb();
    } finally {
      _checkingPermissions = false;
    }
  }

  void _startAlarmPolling() {
    if (!AlarmService.instance.isAndroid) return;
    _alarmPoll?.cancel();
    _alarmPoll = Timer.periodic(const Duration(seconds: 1), (_) => _checkAlarms());
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkAlarms());
  }

  Future<void> _checkAlarms() async {
    if (!mounted || _checking || _dialogOpen ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _checking = true;
    try {
      final alarms = await AlarmService.instance.pendingAndroidAlarms();
      final ctx = _navigatorKey.currentState?.overlay?.context;
      if (!mounted || alarms.isEmpty || ctx == null || !ctx.mounted ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      _dialogOpen = true;
      await showDialog<void>(
        context: ctx,
        barrierDismissible: false,
        builder: (dialogContext) => PopScope(
          canPop: false,
          child: ActivityAlarmDialog(
            alarms: alarms,
            refreshAlarms: AlarmService.instance.pendingAndroidAlarms,
            onDismiss: (ids) async {
              try {
                await AlarmService.instance.dismissAndroidAlarms(ids);
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              } catch (_) {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(content: Text('Impossibile interrompere. Riprova.')),
                  );
                }
              }
            },
          ),
        ),
      );
    } finally {
      final hadDialog = _dialogOpen;
      _dialogOpen = false;
      _checking = false;
      if (hadDialog && mounted) {
        _checkPermissions();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startAlarmPolling();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkPermissions());
  }

  @override
  void dispose() {
    _alarmPoll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startAlarmPolling();
      _checkPermissions();
      AlarmService.instance.syncAllAlarmsFromDb();
    } else {
      _alarmPoll?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Ainapp',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAppPrimary,
          primary: kAppPrimary,
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: kAppPrimary,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: kAppPrimary,
          foregroundColor: Colors.white,
        ),
      ),
      home: const HomeShell(),
    );
  }
}
