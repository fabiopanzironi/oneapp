import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'screens/home_shell.dart';
import 'services/alarm_service.dart';

const Color kAppPrimary = Color(0xFF0D47A1);
const Color kAppAccentSoft = Color(0xFFE3F2FD);
const Color kAppDanger = Color(0xFFC62828);
const Color kAppAccentGold = Color(0xFFF5B800);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('it_IT');
  await AlarmService.instance.init();
  await AlarmService.instance.syncAllAlarmsFromDb();
  runApp(const OneApp());
}

class OneApp extends StatefulWidget {
  const OneApp({super.key});

  @override
  State<OneApp> createState() => _OneAppState();
}

class _OneAppState extends State<OneApp> with WidgetsBindingObserver {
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
      title: 'OneApp',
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
