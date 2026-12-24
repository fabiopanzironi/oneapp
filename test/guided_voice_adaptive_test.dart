import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ainapp/services/voice/voice_activity_parser.dart';
import 'package:ainapp/widgets/attivita/guided_voice_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ainapp/offline_voice_wizard');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<(VoiceActivityDraft?, List<String>)> runWizard(
    WidgetTester tester,
    List<String> answers,
  ) async {
    final prompts = <String>[];
    VoiceActivityDraft? result;
    var index = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'confirm') return null;
      prompts.add((call.arguments as Map)['prompt'] as String);
      if (index >= answers.length) return null;
      return answers[index++];
    });
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await recordGuidedActivity(
                  context,
                  reference: DateTime(2026, 12, 24, 12),
                );
              },
              child: const Text('Avvia'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Avvia'));
    await tester.pumpAndSettle();
    return (result, prompts);
  }

  testWidgets('date and time together skip the third question', (tester) async {
    final (result, prompts) = await runWizard(tester, [
      'campo da tennis',
      'per lunedì tra due settimane alle dieci',
    ]);
    expect(prompts, hasLength(2));
    expect(prompts.any((p) => p.contains('Ora dimmi')), isFalse);
    expect(result?.complete, isTrue);
    expect(result?.date, DateTime(2027, 1, 4));
    expect(result?.hour, 10);
  });

  testWidgets('date without time still asks the third question', (
    tester,
  ) async {
    final (result, prompts) = await runWizard(tester, [
      'campo da tennis',
      'la prima domenica del prossimo mese',
      'nove e trenta',
    ]);
    expect(prompts, hasLength(3));
    expect(prompts.last, 'Ora dimmi l’orario.');
    expect(result?.complete, isTrue);
    expect(result?.date, DateTime(2027, 1, 3));
    expect(result?.hour, 9);
    expect(result?.minute, 30);
  });
}
