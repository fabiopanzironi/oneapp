import '../lib/models/scadenza.dart';

void check(bool valid, String label) {
  if (!valid) throw StateError(label);
  print('OK $label');
}

void main() {
  final original = Scadenza(
    id: 12,
    titolo: 'Campo da tennis',
    categoria: 'Sport',
    importo: 24,
    isEntrata: false,
    periodicita: 'Mensile',
    dataScadenza: DateTime(2026, 12, 25, 16, 30),
    svegliaAnticipoAttiva: true,
    minutiAnticipoSveglia: 90,
    svegliaAttiva: true,
    oraSveglia: '16:30',
    eseguita: false,
    attiva: true,
    serieId: 'serie-1',
    imagePath: 'image.jpg',
    allegatoPath: 'allegato.pdf',
    note: 'Nota originale',
  );
  final deleted = original.copyWith(deletedAt: DateTime.utc(2026, 12, 24));
  check(!original.nelCestino, 'inizialmente visibile');
  check(deleted.nelCestino && deleted.attiva, 'cestino separato da attiva');
  check(!deleted.richiedeReminderOggi, 'promemoria sospeso');
  check(!deleted.richiedeRipetizioneSvegliaScaduta, 'ripetizione sospesa');
  final fromBackup = Scadenza.fromMap(deleted.toMap());
  check(
    fromBackup.deletedAt == deleted.deletedAt,
    'data eliminazione preservata nel backup',
  );
  check(fromBackup.id == original.id, 'ID invariato');
  final restored = fromBackup.copyWith(clearDeletedAt: true);
  check(!restored.nelCestino, 'ripristino');
  check(
    restored.toMap().entries.every((e) => e.value == original.toMap()[e.key]),
    'ripristino preserva integralmente tutti i campi',
  );
  final inactive = original.copyWith(attiva: false);
  check(!inactive.nelCestino, 'disattivata non equivale a eliminata');
  final inactiveRestored = inactive
      .copyWith(deletedAt: DateTime.now())
      .copyWith(clearDeletedAt: true);
  check(
    !inactiveRestored.attiva && !inactiveRestored.nelCestino,
    'disattivata resta tale al ripristino',
  );
  final completed = original.copyWith(
    eseguita: true,
    deletedAt: DateTime.now(),
  );
  check(
    completed.copyWith(clearDeletedAt: true).eseguita,
    'eseguita resta tale',
  );
  final oldMap = original.toMap()..remove('deleted_at');
  check(!Scadenza.fromMap(oldMap).nelCestino, 'backup precedente compatibile');
}
