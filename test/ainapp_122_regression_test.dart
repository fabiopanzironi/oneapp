import 'dart:async';
import 'package:ainapp/models/scadenza.dart';
import 'package:ainapp/services/activities/activity_maps.dart';
import 'package:ainapp/services/settings/advance_notification_settings.dart';
import 'package:ainapp/services/notifications/alarm_service.dart';
import 'package:flutter/foundation.dart';
import 'package:ainapp/widgets/attivita/activity_trash_drag.dart';
import 'package:ainapp/widgets/attivita/offline_voice_dialog.dart';
import 'package:ainapp/widgets/notifications/activity_alarm_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('notifica anticipata iniziale ON, ultimo stato e minuti persistono', () async {
    SharedPreferences.setMockInitialValues({});
    final initial = await AdvanceNotificationSettings.load();
    expect(initial.enabled, isTrue);
    expect(initial.minutes, 1440);
    await const AdvanceNotificationSettings(false, 60).save();
    final disabled = await AdvanceNotificationSettings.load();
    expect(disabled.enabled, isFalse);
    expect(disabled.minutes, 60);
    await const AdvanceNotificationSettings(true, 180).save();
    final enabled = await AdvanceNotificationSettings.load();
    expect(enabled.enabled, isTrue);
    expect(enabled.minutes, 180);
    expect(AdvanceNotificationSettings.normalizeMinutes(17), 1440);
  });

  test('coordinate, link Maps e limiti geografici', () {
    final coordinate = ActivityMaps.uriFor('41.9028, 12.4964')!;
    expect(coordinate.queryParameters['query'], '41.9028,12.4964');
    expect(ActivityMaps.uriFor('-45.25, 170.5'), isNotNull);
    expect(ActivityMaps.uriFor('91, 12'), isNull);
    expect(ActivityMaps.uriFor('41, -181'), isNull);
    expect(ActivityMaps.uriFor('https://maps.app.goo.gl/example'), isNotNull);
    expect(ActivityMaps.uriFor('https://www.google.it/maps/place/Roma'), isNotNull);
    expect(ActivityMaps.uriFor('https://example.com/maps'), isNull);
    expect(ActivityMaps.uriFor('javascript:alert(1)'), isNull);
    expect(ActivityMaps.validate(''), isNull);
    expect(ActivityMaps.validate('testo casuale'), isNotNull);
  });

  test('posizione inclusa in serializzazione, copie e ripristino', () {
    final original = Scadenza(
      id: 2, titolo: 'Tennis', categoria: 'Sport', isEntrata: false,
      periodicita: 'Mensile', dataScadenza: DateTime(2026, 12, 28),
      svegliaAttiva: true, oraSveglia: '17:00', eseguita: true,
      attiva: false, deletedAt: DateTime(2026, 12, 25),
      mapsLocation: '41.9028, 12.4964',
    );
    expect(original.svegliaAnticipoAttiva, isTrue);
    final imported = Scadenza.fromMap(original.toMap());
    expect(imported.mapsLocation, original.mapsLocation);
    expect(imported.copyWith(clearId: true).mapsLocation, original.mapsLocation);
    expect(imported.copyWith(clearMapsLocation: true).mapsLocation, isNull);
    final back = imported.copyWith(clearDeletedAt: true, eseguita: false, attiva: true);
    expect(back.nelCestino, isFalse);
    expect(back.eseguita, isFalse);
    expect(back.attiva, isTrue);
    expect(back.mapsLocation, original.mapsLocation);
    expect(Scadenza.fromMap(original.toMap()..remove('maps_location')).mapsLocation, isNull);
  });

  testWidgets('cestino sempre rosso con icona piena bianca', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: ActivityTrashTarget(onDropped: (_) {}),
    )));
    final icon = tester.widget<Icon>(find.byIcon(Icons.delete));
    expect(icon.color, Colors.white);
    final container = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer));
    final decoration = container.decoration as BoxDecoration;
    expect(decoration.color, const Color(0xFFC62828));
  });

  testWidgets('popup mostra il titolo vero, orario e più sveglie', (tester) async {
    var stopped = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ActivityAlarmDialog(
      alarms: const [
        {'id': 1, 'title': 'Sveglia: Campo da tennis',
         'body': 'Categoria: Sport\nScadenza: 28/12/2026\nOre 17:00'},
        {'id': 2, 'title': 'Sveglia: Visita', 'body': 'Categoria: Salute\nOre 17:00'},
      ],
      onDismiss: (ids) async { expect(ids, [1, 2]); stopped = true; },
    ))));
    expect(find.text('Campo da tennis'), findsOneWidget);
    expect(find.text('Sveglia attività'), findsNothing);
    expect(find.text('17:00'), findsNWidgets(2));
    expect(find.text('Visita'), findsOneWidget);
    await tester.tap(find.text('Interrompi sveglia'));
    await tester.pump();
    expect(stopped, isTrue);
  });

  testWidgets('dettatura note usa il prompt e una pausa fissa di tre secondi', (tester) async {
    SharedPreferences.setMockInitialValues({});
    const channel = MethodChannel('ainapp/offline_voice');
    final reply = Completer<String>();
    MethodCall? captured;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'start') {
        captured = call;
        return reply.future;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    String? result;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => TextButton(
        onPressed: () async { result = await recordOfflineNotes(context); },
        child: const Text('Note'),
      ),
    ))));
    await tester.tap(find.text('Note'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(captured?.method, 'start');
    expect(captured?.arguments['prompt'], 'Registra il messaggio');
    expect(captured?.arguments['trailingSilenceMs'], 3000);
    reply.complete('portare le palline');
    await tester.pumpAndSettle();
    expect(result, 'portare le palline');
  });
  test('privacy sveglie nativa: lettura e scrittura della preferenza', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const channel = MethodChannel('ainapp/android_alerts');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var show = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getLockscreenDetails') return show;
      if (call.method == 'setLockscreenDetails') {
        show = call.arguments as bool;
        return null;
      }
      return null;
    });
    try {
      expect(await AlarmService.instance.getAndroidLockscreenAlarmDetails(), isTrue);
      await AlarmService.instance.setAndroidLockscreenAlarmDetails(false);
      expect(await AlarmService.instance.getAndroidLockscreenAlarmDetails(), isFalse);
      await AlarmService.instance.setAndroidLockscreenAlarmDetails(true);
      expect(await AlarmService.instance.getAndroidLockscreenAlarmDetails(), isTrue);
    } finally {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('popup interna si chiude quando la schermata nativa ha già fermato la sveglia', (tester) async {
    List<Map<String, dynamic>> pending = [
      {'id': 7, 'title': 'Sveglia: Tennis', 'body': 'Categoria: Sport\nOre 17:00'},
    ];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => TextButton(
        child: const Text('Mostra'),
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) => ActivityAlarmDialog(
            alarms: pending,
            refreshAlarms: () async => pending,
            onDismiss: (_) async {},
          ),
        ),
      ),
    ))));
    await tester.tap(find.text('Mostra'));
    await tester.pumpAndSettle();
    expect(find.text('Tennis'), findsOneWidget);
    pending = [];
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Tennis'), findsNothing);
    expect(find.text('Mostra'), findsOneWidget);
  });

}
