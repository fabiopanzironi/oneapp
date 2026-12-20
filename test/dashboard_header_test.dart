import 'package:ainapp/services/settings/unofficial_features_service.dart';
import 'package:ainapp/widgets/common/oneapp_top_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('10 tocchi attivano e altri 10 nascondono Card', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final service = UnofficialFeaturesService.instance;
    await service.setEnabled(false);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: const OneAppTopHeader(enableCardToggle: true),
          body: ValueListenableBuilder<bool>(
            valueListenable: service.enabledNotifier,
            builder: (_, enabled, __) => Text(enabled ? 'Card' : 'Standard'),
          ),
        ),
      ),
    );
    final brand = find.byKey(const ValueKey('ainapp-dashboard-brand'));
    for (var i = 0; i < 9; i++) {
      await tester.tap(brand);
      await tester.pump();
    }
    expect(find.text('Standard'), findsOneWidget);
    await tester.tap(brand);
    await tester.pumpAndSettle();
    expect(find.text('Card'), findsOneWidget);
    expect((await SharedPreferences.getInstance())
        .getBool('oneapp_unofficial_features_enabled_v1'), isTrue);
    for (var i = 0; i < 10; i++) {
      await tester.tap(brand);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Standard'), findsOneWidget);
    expect((await SharedPreferences.getInstance())
        .getBool('oneapp_unofficial_features_enabled_v1'), isFalse);
  });

  testWidgets('intestazione normale non attiva la funzione segreta', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(appBar: OneAppTopHeader(subtitle: 'Calendario'))),
    );
    expect(find.byKey(const ValueKey('ainapp-dashboard-brand')), findsNothing);
  });

}
