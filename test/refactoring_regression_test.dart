import 'package:ainapp/models/scadenza.dart';
import 'package:ainapp/models/scadenze_calendar_index.dart';
import 'package:ainapp/services/assets/asset_image_catalog.dart';
import 'package:ainapp/utils/attivita_form_utils.dart';
import 'package:ainapp/widgets/attivita/attivita_accordion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Scadenza item(int id, DateTime date, {String? attachment}) => Scadenza(
  id: id,
  titolo: 'Attività $id',
  categoria: 'Altro',
  isEntrata: false,
  periodicita: 'Mensile',
  dataScadenza: date,
  svegliaAttiva: true,
  oraSveglia: '09:00',
  eseguita: false,
  attiva: true,
  allegatoPath: attachment,
);

void main() {
  test('Calendar index orders and selects days and months without mutating input', () {
    final a = item(1, DateTime(2026, 12, 31, 12));
    final b = item(2, DateTime(2026, 12, 31, 9));
    final c = item(3, DateTime(2027, 1, 1));
    final original = [a, c, b];
    final index = ScadenzeCalendarIndex(original);
    expect(index.ordered.map((s) => s.id), [2, 1, 3]);
    expect(index.day(DateTime(2026, 12, 31, 23)), [b, a]);
    expect(index.month(2027, 1), [c]);
    expect(index.day(DateTime(2026, 12, 1)), isEmpty);
    expect(original, [a, c, b]);
    expect(() => index.ordered.clear(), throwsUnsupportedError);
  });

  test('Recurrence handles end of month and leap year without changing time', () {
    final start = DateTime(2024, 1, 31, 9, 15);
    expect(aggiungiPeriodo(start, 'Mensile', 1), DateTime(2024, 2, 29, 9, 15));
    expect(aggiungiPeriodo(start, 'Mensile', 2), DateTime(2024, 3, 31, 9, 15));
    expect(aggiungiPeriodo(start, 'Una tantum', 2), start);
    expect(aggiungiPeriodo(start, 'Quadrimestrale', 1), DateTime(2024, 5, 31, 9, 15));
  });

  test('Copy clears ID and attachment only when requested', () {
    final original = item(10, DateTime(2026, 12, 20), attachment: 'document.pdf');
    final copy = original.copyWith(clearId: true, clearAllegato: true);
    expect(original.id, 10);
    expect(original.allegatoPath, 'document.pdf');
    expect(copy.id, isNull);
    expect(copy.allegatoPath, isNull);
    expect(original.copyWith().id, 10);
  });

  test('Shared form formatting and normalization', () {
    expect(parseAttivitaImporto(' 12,50 '), 12.5);
    expect(parseAttivitaImporto(''), isNull);
    expect(parseAttivitaImporto('invalid'), isNull);
    expect(formatAttivitaTime(const TimeOfDay(hour: 9, minute: 5)), '09:05');
    expect(AssetImageCatalog.normalizePath(r'assets\images\test.png'), 'assets/images/test.png');
    expect(AssetImageCatalog.isAssetPath(' assets/images/test.png '), isTrue);
    expect(AssetImageCatalog.isAssetPath(null), isFalse);
  });

  testWidgets('Shared accordion keeps content hidden until expanded', (tester) async {
    bool open = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StatefulBuilder(
      builder: (context, setState) => AttivitaAccordion(
        icon: Icons.alarm,
        title: 'Notifiche, sveglie e frequenze',
        isOpen: open,
        onToggle: () => setState(() => open = !open),
        child: const Text('Notifica anticipata'),
      ),
    ))));
    expect(find.text('Notifica anticipata'), findsNothing);
    await tester.tap(find.text('Notifiche, sveglie e frequenze'));
    await tester.pumpAndSettle();
    expect(find.text('Notifica anticipata'), findsOneWidget);
  });
}
