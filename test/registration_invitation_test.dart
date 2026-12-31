import 'dart:io';
import 'package:ainapp/models/scadenza.dart';
import 'package:ainapp/services/database/database_helper.dart';
import 'package:ainapp/services/registration/registration_service.dart';
import 'package:ainapp/widgets/account/account_settings_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeAccountClient implements AccountClient {
  @override
  AccountProfile? profile;
  int mailCalls = 0, resetCalls = 0, createCalls = 0;
  bool mailFails = false, verifiedOnRefresh = false;
  @override
  Future<void> initialize() async {}
  @override
  Future<void> create(String name, String email, String password) async {
    createCalls++;
    profile =
        AccountProfile(uid: 'test', email: email, name: name, verified: false);
  }

  @override
  Future<void> signIn(String email, String password) =>
      create('Test User', email, password);
  @override
  Future<void> refresh() async {
    final old = profile;
    if (old != null && verifiedOnRefresh) {
      profile = AccountProfile(
          uid: old.uid, email: old.email, name: old.name, verified: true);
    }
  }

  @override
  Future<void> sendVerification() async {
    mailCalls++;
    if (mailFails) throw const RegistrationException('Errore di rete');
  }

  @override
  Future<void> resetPassword(String email) async {
    resetCalls++;
  }

  @override
  Future<void> updateName(String name) async {
    final old = profile!;
    profile = AccountProfile(
        uid: old.uid, email: old.email, name: name, verified: old.verified);
  }

  @override
  Future<void> changeEmail(String email, String password) async {}
  @override
  Future<void> signOut() async {
    profile = null;
  }

  @override
  Future<void> delete(String password) => signOut();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('La registrazione è facoltativa senza limite di attività', () async {
    final service = RegistrationService(client: FakeAccountClient());
    await service.load();
    for (final count in [0, 1, 2, 3, 10, 100, 10000]) {
      expect(await service.claimRegistrationInvitation(count), isFalse);
    }
    expect(await service.shouldShowThreeMonthPostSplashPopup(), isFalse);
    expect(service.isRegistered, isFalse);
  });
  test(
      'Vecchia verifica OTP non concede identità Firebase e non rimuove dati locali',
      () async {
    SharedPreferences.setMockInitialValues({
      'ainapp_email_verified_v2': true,
      'ainapp_reg_email': 'old@example.invalid',
      'oneapp_custom_categories_v1': ['Casa']
    });
    final service = RegistrationService(client: FakeAccountClient());
    await service.load();
    expect(service.isRegistered, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('ainapp_email_verified_v2'), isFalse);
    expect(prefs.getStringList('oneapp_custom_categories_v1'), ['Casa']);
  });
  test(
      'Email fallita: account pendente, niente seconda creazione, limite reinvio',
      () async {
    final client = FakeAccountClient()..mailFails = true;
    final service = RegistrationService(client: client);
    await service.create(
        nome: 'Test',
        cognome: 'User',
        email: 'test@example.invalid',
        password: 'a-safe-test-password');
    await expectLater(
        service.sendVerification(), throwsA(isA<RegistrationException>()));
    expect(service.isRegistered, isFalse);
    expect(service.profile!.email, 'test@example.invalid');
    expect(client.createCalls, 1);
    await expectLater(
        service.sendVerification(),
        throwsA(isA<RegistrationException>()
            .having((e) => e.message, 'message', contains('Attendi'))));
    expect(client.mailCalls, 1);
    await service.refresh();
    expect(service.isRegistered, isFalse);
    client.verifiedOnRefresh = true;
    await service.refresh();
    expect(service.isRegistered, isTrue);
    await service.sendVerification();
    expect(client.mailCalls, 1);
    await service.delete('a-safe-test-password');
    expect(service.profile, isNull);
  });
  test('Input non valido e limite recupero password anche tra istanze',
      () async {
    final client = FakeAccountClient();
    final service = RegistrationService(client: client);
    await expectLater(
        service.create(
            nome: 'Test',
            cognome: 'User',
            email: 'not-an-email',
            password: 'short'),
        throwsA(isA<RegistrationException>()));
    expect(client.createCalls, 0);
    expect(RegistrationService.validEmail('fabio@example.invalid'), isTrue);
    expect(RegistrationService.validEmail('abc @example.invalid'), isFalse);
    await service.resetPassword('test@example.invalid');
    expect(client.resetCalls, 1);
    await expectLater(
        RegistrationService(client: client)
            .resetPassword('another@example.invalid'),
        throwsA(isA<RegistrationException>()));
    expect(client.resetCalls, 1);
  });
  testWidgets('La schermata account si può chiudere senza registrarsi',
      (tester) async {
    final client = FakeAccountClient();
    final service = RegistrationService(client: client);
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (ctx) => Scaffold(
                body: TextButton(
                    onPressed: () => Navigator.of(ctx).push(MaterialPageRoute(
                        builder: (_) => AccountSettingsPage(service: service))),
                    child: const Text('Apri account'))))));
    await tester.tap(find.text('Apri account'));
    await tester.pumpAndSettle();
    expect(find.text('Crea il tuo account'), findsOneWidget);
    await tester.tap(find.text('Continua senza registrarti'));
    await tester.pumpAndSettle();
    expect(find.text('Apri account'), findsOneWidget);
    expect(client.createCalls, 0);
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
