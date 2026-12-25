import 'package:ainapp/models/scadenza.dart';
import 'package:ainapp/widgets/attivita/activity_trash_drag.dart';
import 'package:ainapp/widgets/attivita/stato_filter_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final activity = Scadenza(
    id: 7,
    titolo: 'Campo da tennis',
    categoria: 'Sport',
    isEntrata: false,
    periodicita: 'Una tantum',
    dataScadenza: DateTime(2026, 12, 25),
    svegliaAttiva: true,
    oraSveglia: '16:00',
    eseguita: false,
    attiva: true,
  );

  testWidgets('pressione prolungata, trascinamento e rilascio sul cestino', (
    tester,
  ) async {
    bool dragging = false;
    int? dropped;
    int taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Stack(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: ActivityTrashDraggable(
                    activity: activity,
                    onStarted: () => setState(() => dragging = true),
                    onEnded: () => setState(() => dragging = false),
                    child: InkWell(
                      onTap: () => taps++,
                      child: const SizedBox(
                        width: 220,
                        height: 80,
                        child: Center(child: Text('Tennis')),
                      ),
                    ),
                  ),
                ),
                if (dragging)
                  Align(
                    alignment: Alignment.centerRight,
                    child: ActivityTrashTarget(
                      onDropped: (a) => dropped = a.id,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Tennis'));
    expect(taps, 1);
    expect(find.byType(ActivityTrashTarget), findsNothing);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Tennis')),
    );
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.byType(ActivityTrashTarget), findsOneWidget);
    await gesture.moveTo(tester.getCenter(find.byType(ActivityTrashTarget)));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(dropped, 7);
    expect(find.byType(ActivityTrashTarget), findsNothing);

    dropped = null;
    final cancelled = await tester.startGesture(
      tester.getCenter(find.text('Tennis')),
    );
    await tester.pump(const Duration(milliseconds: 650));
    await cancelled.moveTo(const Offset(350, 60));
    await cancelled.up();
    await tester.pumpAndSettle();
    expect(dropped, isNull);
    expect(find.byType(ActivityTrashTarget), findsNothing);
  });

  testWidgets('il filtro Eliminate è dopo Eseguite e selezionabile', (
    tester,
  ) async {
    FiltroStatoReminder value = FiltroStatoReminder.tutte;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 328,
              child: StatefulBuilder(
                builder: (context, setState) => StatoFilterBar(
                  filter: value,
                  showCompleted: false,
                  scaduteCount: 1,
                  eseguiteCount: 2,
                  deletedCount: 3,
                  onChanged: (filter, _) => setState(() => value = filter),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Eliminate (3)'), findsOneWidget);
    expect(
      tester.getCenter(find.text('Eliminate (3)')).dx,
      greaterThan(tester.getCenter(find.text('Eseguite (2)')).dx),
    );
    await tester.tap(find.text('Eliminate (3)'));
    await tester.pumpAndSettle();
    expect(value, FiltroStatoReminder.eliminate);
    expect(tester.takeException(), isNull);
  });
}
