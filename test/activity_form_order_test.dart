import 'package:ainapp/services/settings/activity_field_order_settings.dart';
import 'package:ainapp/widgets/attivita/activity_reorderable_form.dart';
import 'package:ainapp/widgets/attivita/attivita_accordion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('recupera l’ordine precedente filtrando immagine e categoria', () async {
    expect(await ActivityFieldOrderSettings.load(),
        ActivityFieldOrderSettings.defaultOrder);
    SharedPreferences.setMockInitialValues({
      ActivityFieldOrderSettings.preferenceKey: [
        'maps',
        'image',
        'notes',
        'category',
        'maps',
        'unknown',
      ],
    });
    expect(await ActivityFieldOrderSettings.load(), [
      ActivityFormField.maps,
      ActivityFormField.notes,
      ActivityFormField.notifications,
      ActivityFormField.amount,
      ActivityFormField.attachments,
    ]);
  });

  test('spostamenti in entrambe le direzioni e ultimo ordine persistente',
      () async {
    final initial = await ActivityFieldOrderSettings.load();
    final movedUp =
        ActivityFieldOrderSettings.move(initial, initial.length - 1, 0);
    expect(movedUp.first, ActivityFormField.maps);
    final movedDown =
        ActivityFieldOrderSettings.move(movedUp, 0, initial.length);
    expect(movedDown, initial);
    final firstWrite = ActivityFieldOrderSettings.save(movedDown);
    final lastWrite = ActivityFieldOrderSettings.save(movedUp);
    await Future.wait([firstWrite, lastWrite]);
    expect(await ActivityFieldOrderSettings.load(), movedUp);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(ActivityFieldOrderSettings.preferenceKey),
        movedUp.map((field) => field.name).toList());
  });

  testWidgets('pressione lunga sul campo, senza maniglie, ordine condiviso',
      (tester) async {
    final notes = TextEditingController(text: 'Nota già inserita');
    addTearDown(notes.dispose);
    Widget form(String name) => MaterialApp(
          home: Scaffold(
            body: ActivityReorderableForm(
              key: ValueKey(name),
              header: const Column(
                children: [
                  Text('Immagine'),
                  Text('Titolo'),
                  Text('Data e orario'),
                  Text('Categoria'),
                ],
              ),
              footer: const Text('Salva'),
              fields: {
                for (final field in ActivityFormField.values)
                  field: AttivitaAccordion(
                    icon: Icons.notes,
                    title: field.name,
                    isOpen: field == ActivityFormField.notes,
                    onToggle: () {},
                    child: field == ActivityFormField.notes
                        ? TextField(controller: notes)
                        : const SizedBox.shrink(),
                  ),
              },
            ),
          ),
        );
    await tester.pumpWidget(form('new'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.drag_indicator), findsNothing);
    expect(find.byType(ReorderableDelayedDragStartListener), findsNWidgets(5));

    final first = find.text('notifications');
    final amount = find.text('amount');
    final from = tester.getCenter(amount);
    final to = tester.getCenter(first) - const Offset(0, 42);
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600));
    for (var step = 1; step <= 8; step++) {
      await gesture.moveTo(Offset.lerp(from, to, step / 8)!);
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(amount).dy, lessThan(tester.getTopLeft(first).dy));
    expect(tester.getTopLeft(find.text('Categoria')).dy,
        lessThan(tester.getTopLeft(amount).dy));
    expect(notes.text, 'Nota già inserita');

    await tester.pumpWidget(form('edit'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(amount).dy, lessThan(tester.getTopLeft(first).dy));
    expect(notes.text, 'Nota già inserita');
    // La categoria non è un item riordinabile né contiene un listener.
    expect(
        find.ancestor(
          of: find.text('Categoria'),
          matching: find.byType(ReorderableDelayedDragStartListener),
        ),
        findsNothing);
    expect(
        find.ancestor(
          of: find.byType(TextField),
          matching: find.byType(ReorderableDelayedDragStartListener),
        ),
        findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('tap breve apre la sezione senza riordinarla', (tester) async {
    var open = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (_, setState) => ActivityReorderableForm(
            header: const Text('Categoria'),
            footer: const Text('Salva'),
            fields: {
              for (final field in ActivityFormField.values)
                field: AttivitaAccordion(
                  icon: Icons.notes,
                  title: field.name,
                  isOpen: field == ActivityFormField.notes && open,
                  onToggle: () => setState(() => open = !open),
                  child: const Text('Contenuto note'),
                ),
            },
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('notes'));
    await tester.pumpAndSettle();
    expect(find.text('Contenuto note'), findsOneWidget);
    expect(find.byIcon(Icons.drag_indicator), findsNothing);
  });
}
