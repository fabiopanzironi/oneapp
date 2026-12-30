import 'dart:io';

import 'package:ainapp/models/scadenza.dart';
import 'package:ainapp/screens/settings/settings_screen.dart';
import 'package:ainapp/services/database/database_helper.dart';
import 'package:ainapp/services/registration/registration_client.dart';
import 'package:ainapp/services/registration/registration_service.dart';
import 'package:ainapp/widgets/account/account_settings_dialog.dart';
import 'package:ainapp/widgets/account/registration_unlock_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Nessun invito o blocco a qualsiasi numero di attività completate',
      () async {
    SharedPreferences.setMockInitialValues({});
    final registration = RegistrationService.instance;
    expect(RegistrationService.enabled, isFalse);
    await registration.load();
    await registration.markThreeMonthPopupShown();
    for (final count in [0, 1, 2, 3, 10, 100, 10000]) {
      expect(await registration.claimRegistrationInvitation(count), isFalse);
    }
    expect(await registration.shouldShowThreeMonthPostSplashPopup(), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
  });

  test(
      'Servizio email sospeso: richieste e verifiche rifiutate prima di modificare il profilo',
      () async {
    const existing = <String, Object>{
      'ainapp_email_verified_v2': true,
      'ainapp_reg_email': 'old@example.invalid',
      'ainapp_reg_pending_challenge': 'previous',
    };
    SharedPreferences.setMockInitialValues(existing);
    final service = RegistrationService.instance;
    final suspended = throwsA(isA<RegistrationException>()
        .having((e) => e.message, 'message', contains('sospeso')));
    await expectLater(
        const RegistrationClient().call('sendRegistrationCodeEmail', {}),
        suspended);
    await expectLater(
        service.requestVerificationCode(
            nome: 'Test', cognome: 'User', email: 'new@example.invalid'),
        suspended);
    await expectLater(
        service.beginEmailChange(
            nome: 'Test', cognome: 'User', newEmail: 'new@example.invalid'),
        suspended);
    await expectLater(service.verifyEmailChange('12345'), suspended);
    await expectLater(
        service.verifyAndCompleteRegistration('12345'), suspended);
    await expectLater(
        service.updateProfileOnly(nome: 'Test', cognome: 'User'), suspended);
    final prefs = await SharedPreferences.getInstance();
    expect({for (final key in prefs.getKeys()) key: prefs.get(key)}, existing);
  });

  testWidgets(
      'Account e registrazione invisibili anche nella ricerca impostazioni',
      (tester) async {
    SharedPreferences.setMockInitialValues({'ainapp_email_verified_v2': true});
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    expect(find.text('Account'), findsNothing);
    expect(find.text('Profilo e registrazione'), findsNothing);
    expect(find.text('Funzionalità'), findsOneWidget);
    expect(find.text('Backup e ripristino'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'registrazione');
    await tester.pumpAndSettle();
    expect(find.text('Nessuna impostazione trovata'), findsOneWidget);
    final context = tester.element(find.byType(SettingsScreen));
    expect(await showRegistrationUnlockDialog(context, asPage: true), isFalse);
    expect(await showAccountSettingsPage(context), isFalse);
    expect(await showAccountSettingsDialog(context), isFalse);
    await showThreeMonthMilestoneDialog(context);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  test(
      'Database reale: inserimento singolo, multiplo e completamento di 250 attività senza account',
      () async {
    SharedPreferences.setMockInitialValues({});
    final dir = await Directory.systemTemp.createTemp('ainapp_unlimited_test_');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
    final helper = DatabaseHelper.instance;
    addTearDown(() async {
      final db = await helper.database;
      await db.close();
      messenger.setMockMethodCallHandler(channel, null);
      await dir.delete(recursive: true);
    });
    Scadenza activity(int i) => Scadenza(
          titolo: 'Attività $i',
          categoria: 'Casa',
          isEntrata: false,
          periodicita: 'Nessuna',
          dataScadenza: DateTime(2026, 12, 30),
          svegliaAttiva: false,
          oraSveglia: '09:00',
          eseguita: false,
          attiva: false,
        );
    for (var i = 0; i < 10; i++) {
      expect(await helper.insertScadenza(activity(i)), greaterThan(0));
    }
    final ids = await helper
        .insertScadenze(List.generate(240, (i) => activity(i + 10)));
    expect(ids.length, 240);
    final all = await helper.getAllScadenze();
    expect(all.length, 250);
    for (final row in all) {
      expect(await helper.updateScadenza(row.copyWith(eseguita: true)), 1);
    }
    final completed = await helper.getAllScadenze();
    expect(completed.length, 250);
    expect(completed.every((row) => row.eseguita), isTrue);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });
}
