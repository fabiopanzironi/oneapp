import 'dart:async';
import 'package:ainapp/utils/in_flight.dart';
import 'package:ainapp/services/attachments/allegato_attivita_helper.dart';
import 'package:ainapp/services/notifications/alarm_service.dart';
import 'package:ainapp/models/scadenza.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Concurrent calls share the in-flight task and completed calls retry', () async {
    final gate = InFlight<int>();
    final completer = Completer<int>();
    int calls = 0;
    Future<int> task() {
      calls++;
      return completer.future;
    }
    final first = gate.run(task);
    final second = gate.run(task);
    expect(identical(first, second), isTrue);
    completer.complete(42);
    expect(await first, 42);
    expect(await second, 42);
    expect(calls, 1);
    expect(await gate.run(() async => 43), 43);
    expect(gate.pending, isNull);
  });

  test('Failed in-flight task does not prevent retry', () async {
    final gate = InFlight<int>();
    await expectLater(gate.run(() async => throw StateError('failed')),
        throwsStateError);
    expect(await gate.run(() async => 7), 7);
  });

  test('Attachment format remains compatible and limited to three paths', () {
    final paths = [' a.pdf ', 'a.pdf', '', 'b.png', 'c.txt', 'd.pdf'];
    final encoded = AllegatoAttivitaHelper.encodeAllegati(paths);
    expect(encoded, 'a.pdf|||b.png|||c.txt');
    expect(AllegatoAttivitaHelper.decodeAllegati(encoded),
        ['a.pdf', 'b.png', 'c.txt']);
    expect(AllegatoAttivitaHelper.encodeAllegati([' ']), isNull);
  });

  test('Alarm grouping retains chronological order and repetition rules', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    Scadenza item(int id, DateTime date, String time, {bool completed = false}) =>
        Scadenza(id: id, titolo: 'Attività $id', categoria: 'Altro',
          isEntrata: false, periodicita: 'Una tantum', dataScadenza: date,
          svegliaAttiva: true, oraSveglia: time, eseguita: completed, attiva: true);
    final items = [
      item(1, today, '9:5'),
      item(2, DateTime(today.year, today.month, today.day - 1), '09:05'),
      item(3, today, '08:00'),
      item(4, today, '09:05', completed: true),
      item(5, DateTime(today.year, today.month, today.day + 1), '09:05'),
    ];
    final service = AlarmService.instance;
    final groups = service.raggruppaSveglieAttiveOggiPerOrario(items);
    expect(groups.map((g) => g.ora), ['08:00', '09:05']);
    expect(groups.last.scadenze.map((s) => s.id), [2, 1]);
    final noExpired = service.raggruppaSveglieAttiveOggiPerOrario(items,
        ripetiScadute: false);
    expect(noExpired.last.scadenze.map((s) => s.id), [1]);
  });
}
