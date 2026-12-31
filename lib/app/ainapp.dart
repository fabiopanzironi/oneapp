import 'dart:async';

import '../services/activities/incoming_share.dart';

import 'package:flutter/material.dart';

import '../screens/onboarding/intro_screen.dart';
import '../screens/home/home_shell.dart';
import '../screens/settings/settings_screen.dart';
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
  bool _introOpening = false;
  Timer? _introRetry;

  void _scheduleIntroRetry() {
    if (!mounted ||
        _introRetry?.isActive == true ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
      return;
    _introRetry = Timer(const Duration(milliseconds: 700), () {
      _introRetry = null;
      if (mounted) unawaited(_maybeShowIntro());
    });
  }

  Future<void> _maybeShowIntro() async {
    if (_introOpening ||
        !mounted ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
      return;
    _introOpening = true;
    try {
      final nav = _navigatorKey.currentState;
      final ctx = nav?.overlay?.context;
      if (nav == null || ctx == null || !ctx.mounted) {
        _scheduleIntroRetry();
        return;
      }
      var deferred = false;
      await showAinappIntroIfNeeded(
        ctx,
        canOpen: () {
          final available = mounted &&
              !nav.canPop() &&
              !_dialogOpen &&
              !_checkingPermissions &&
              !androidPermissionsDialogVisible &&
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed;
          deferred = !available;
          return available;
        },
      );
      // On the very first launch, another system dialog or shared-file screen
      // may have priority. Try again on the root screen, never over editing.
      if (deferred) _scheduleIntroRetry();
    } catch (_) {
      // An unavailable preferences store must not block everyday use.
    } finally {
      _introOpening = false;
    }
  }

  // L'unico splash è quello nativo di Android.
  Future<void> _onReady() async {
    await _checkAlarms();
    if (!mounted) return;
    if (IncomingShare.supported) await IncomingShare.drain(_navigatorKey);
    if (mounted) await _checkPermissions();
    if (mounted) await _maybeShowIntro();
  }

  bool _dialogOpen = false;
  bool _checking = false;
  bool _checkingPermissions = false;
  bool _permissionPromptOffered = false;

  Future<void> _checkPermissions() async {
    if (!AlarmService.instance.isAndroid ||
        !mounted ||
        _checkingPermissions ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _checkingPermissions = true;
    try {
      if (await permissionsPromptAcknowledged()) return;
      final status = await AlarmService.instance.androidStatus();
      if (!mounted ||
          androidAlertsReady(status) ||
          _permissionPromptOffered ||
          _dialogOpen ||
          androidPermissionsDialogVisible) {
        return;
      }
      final pending = await AlarmService.instance.pendingAndroidAlarms();
      final ctx = _navigatorKey.currentState?.overlay?.context;
      if (!mounted ||
          pending.isNotEmpty ||
          ctx == null ||
          !ctx.mounted ||
          _dialogOpen ||
          androidPermissionsDialogVisible ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      _permissionPromptOffered = true;
      await showAndroidAlertPermissionsDialog(ctx, initialStatus: status);
      await acknowledgePermissionsPrompt();
      await AlarmService.instance.syncAllAlarmsFromDb();
    } finally {
      _checkingPermissions = false;
    }
  }

  void _startAlarmPolling() {
    if (!AlarmService.instance.isAndroid) return;
    _alarmPoll?.cancel();
    _alarmPoll = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _checkAlarms(),
    );
  }

  Future<void> _checkAlarms() async {
    if (!mounted ||
        _checking ||
        _dialogOpen ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _checking = true;
    try {
      final alarms = await AlarmService.instance.pendingAndroidAlarms();
      final ctx = _navigatorKey.currentState?.overlay?.context;
      if (!mounted ||
          alarms.isEmpty ||
          ctx == null ||
          !ctx.mounted ||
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
                    const SnackBar(
                      content: Text('Impossibile interrompere. Riprova.'),
                    ),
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
    if (IncomingShare.supported) {
      IncomingShare.channel.setMethodCallHandler((call) async {
        if (call.method == 'available' && mounted)
          await IncomingShare.drain(_navigatorKey);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_onReady());
    });
  }

  @override
  void dispose() {
    _introRetry?.cancel();
    _alarmPoll?.cancel();
    if (IncomingShare.supported)
      IncomingShare.channel.setMethodCallHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startAlarmPolling();
      unawaited(_onReady());
      AlarmService.instance.syncAllAlarmsFromDb();
    } else {
      _introRetry?.cancel();
      _introRetry = null;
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
      routes: {'/settings': (_) => const SettingsScreen()},
      home: const HomeShell(),
    );
  }
}
