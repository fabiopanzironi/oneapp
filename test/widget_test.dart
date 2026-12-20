import 'package:ainapp/main.dart';
import 'package:ainapp/widgets/common/oneapp_top_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Ainapp is the application widget', () {
    expect(const Ainapp(), isA<StatefulWidget>());
  });

  testWidgets('Header shows only Ainapp, even when a legacy subtitle is supplied', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          appBar: OneAppTopHeader(subtitle: 'Dashboard'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ainapp'), findsOneWidget);
    expect(find.text('Dashboard'), findsNothing);
  });
}
