import 'package:flutter/material.dart';
import '../screens/home/home_shell.dart';
import '../services/notifications/alarm_service.dart';
import 'app_colors.dart';

class Ainapp extends StatefulWidget {
  const Ainapp({super.key});

  @override
  State<Ainapp> createState() => _AinappState();
}

class _AinappState extends State<Ainapp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AlarmService.instance.syncAllAlarmsFromDb();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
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
