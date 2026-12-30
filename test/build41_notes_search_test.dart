import 'package:ainapp/models/fedelta_card.dart';
import 'package:ainapp/widgets/attivita/activity_notes_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Documenti: ricerca per descrizione oppure note, senza distinzione di maiuscole', () {
    const document = FedeltaCard(
      nome: 'Patente di guida',
      codice: 'Scadenza annuale',
    );
    expect(document.matchesDocumentQuery(' PATENTE '), isTrue);
    expect(document.matchesDocumentQuery('annuale'), isTrue);
    expect(document.matchesDocumentQuery('ScAdEnZa'), isTrue);
    expect(document.matchesDocumentQuery('passaporto'), isFalse);
    expect(document.matchesDocumentQuery('  '), isTrue);
  });

  testWidgets('Note: quarta riga scorrevole e microfono solo senza focus', (tester) async {
    final controller = TextEditingController(text: 'Uno\nDue\nTre');
    var microphoneTaps = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Column(children: [
      const Text('Fuori dalle note'),
      ActivityNotesField(
        controller: controller,
        showMicrophone: true,
        onMicrophone: () => microphoneTaps++,
      ),
    ]))));
    final field = find.byType(TextFormField);
    final mic = find.byTooltip('Detta le note');
    expect(mic, findsOneWidget);
    await tester.tap(mic);
    expect(microphoneTaps, 1);
    await tester.tap(field);
    await tester.pump();
    expect(mic, findsNothing);
    await tester.enterText(field, 'Uno\nDue\nTre\nQuattro');
    await tester.pumpAndSettle();
    final scrollbar = tester.widget<Scrollbar>(find.byType(Scrollbar));
    expect(scrollbar.thumbVisibility, isTrue);
    expect(scrollbar.controller!.position.maxScrollExtent, greaterThan(0));
    expect(controller.text, 'Uno\nDue\nTre\nQuattro');
    await tester.tap(find.text('Fuori dalle note'));
    await tester.pump();
    expect(mic, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
