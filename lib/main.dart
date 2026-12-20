import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'services/notifications/alarm_service.dart';
import 'services/registration/registration_service.dart';

import 'app/ainapp.dart';
export 'app/ainapp.dart';
export 'app/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('it_IT');
  await RegistrationService.instance.load();
  await AlarmService.instance.init();
  await AlarmService.instance.syncAllAlarmsFromDb();
  runApp(const Ainapp());
}

