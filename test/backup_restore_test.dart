import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ainapp/services/backup/activity_backup_codec.dart';
import 'package:ainapp/services/database/activity_restore_transaction.dart';

Map<String,Object?> row(String title, {int? id, int? rank, String? series, String category='Casa'}) => {
  'id':id,'titolo':title,'categoria':category,'data_scadenza':'2026-12-26T09:00:00',
  'synced':0,'dashboard_order':rank,'serie_id':series,
};

void main() {
  sqfliteFfiInit();
  late Database db;
  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute('CREATE TABLE scadenze (id INTEGER PRIMARY KEY AUTOINCREMENT, titolo TEXT NOT NULL CHECK(titolo != \'FAIL\'), categoria TEXT NOT NULL, data_scadenza TEXT NOT NULL, synced INTEGER, dashboard_order INTEGER, serie_id TEXT)');
    await db.execute('CREATE TABLE categorie (id INTEGER PRIMARY KEY AUTOINCREMENT, nome TEXT NOT NULL UNIQUE)');
    await db.execute('CREATE TABLE tasklists (id INTEGER PRIMARY KEY, title TEXT NOT NULL)');
    await db.insert('categorie', {'nome':'Casa'});
    await db.insert('tasklists', {'id':1,'title':'Tasklist esistente'});
    await db.insert('scadenze', row('Esistente',id:10,rank:7,series:'serie1'));
  });
  tearDown(() async { await db.close(); });
  test('Append keeps existing rows unchanged, creates unique IDs and independent series', () async {
    final old=(await db.query('scadenze')).single;
    await restoreActivityRows(db,[row('Nuova',id:10,rank:0,series:'serie1',category:'casa'),row('Nuova2',id:11,rank:1,series:'serie1')],replaceExisting:false);
    final rows=await db.query('scadenze',orderBy:'id');
    expect(rows.length,3);expect(rows.first,old);
    expect(rows[1]['id'],isNot(10));expect(rows[1]['dashboard_order'],8);expect(rows[2]['dashboard_order'],9);
    expect(rows[1]['serie_id'],isNot('serie1'));expect(rows[1]['serie_id'],rows[2]['serie_id']);
    expect((await db.query('categorie')).length,1);
    expect((await db.query('tasklists')).single['title'],'Tasklist esistente');
  });
  test('Overwrite replaces only activities, preserving other tables', () async {
    await restoreActivityRows(db,[row('Ripristinata',id:10,rank:0)],replaceExisting:true);
    final rows=await db.query('scadenze');expect(rows.length,1);expect(rows.single['titolo'],'Ripristinata');
    expect(rows.single['id'],isNot(10));expect((await db.query('tasklists')).length,1);expect((await db.query('categorie')).length,1);
  });
  test('Failed insert rolls back replacement and preserves original data', () async {
    await expectLater(restoreActivityRows(db,[row('Nuova',category:'Nuova categoria'),row('FAIL')],replaceExisting:true),throwsA(anything));
    expect((await db.query('scadenze')).single['titolo'],'Esistente');expect((await db.query('categorie')).single['nome'],'Casa');
  });
  test('Empty and malformed backups cannot delete current data', () async {
    await expectLater(restoreActivityRows(db,[],replaceExisting:true),throwsFormatException);
    await expectLater(restoreActivityRows(db,[row('')],replaceExisting:true),throwsFormatException);
    expect((await db.query('scadenze')).single['titolo'],'Esistente');
  });
  test('Valid legacy and current backups decode before restore', () {
    final source={'backupAt':'2026-12-26','count':1,'scadenze':[{'id':9,'titolo':'Spesa','categoria':'Casa','data_scadenza':'2026-12-26T19:00:00','ora_sveglia':'19:00','sveglia_anticipo_attiva':1,'minuti_anticipo_sveglia':45,'dashboard_order':3,'maps_location':'41.9,12.5','note':'Test','deleted_at':'2026-12-25T10:00:00'}]};
    final decoded=ActivityBackupCodec.decode(jsonEncode(source)).single;
    expect(decoded.id,isNull);expect(decoded.titolo,'Spesa');expect(decoded.oraSveglia,'19:00');expect(decoded.dashboardOrder,3);expect(decoded.mapsLocation,'41.9,12.5');expect(decoded.note,'Test');expect(decoded.nelCestino,isTrue);expect(decoded.svegliaAnticipoAttiva,isTrue);expect(decoded.minutiAnticipoSveglia,45);
    final legacy=ActivityBackupCodec.decode('[{"title":"Visita","date":"28/12/2026","ora":"9:00"}]').single;
    expect(legacy.dataScadenza,DateTime(2026,12,28));expect(legacy.oraSveglia,'09:00');
  });
  test('Rejects an invalid or partial JSON before overwrite', () {
    expect(()=>ActivityBackupCodec.decode('[]'),throwsFormatException);
    expect(()=>ActivityBackupCodec.decode('{"scadenze":[{"titolo":"OK","data_scadenza":"2026-12-26"},{"titolo":"Bad","data_scadenza":"invalid"}]}'),throwsFormatException);
    expect(()=>ActivityBackupCodec.decode('{"backupAt":"2026-12-26","count":2,"scadenze":[{"titolo":"OK","data_scadenza":"2026-12-26"}]}'),throwsFormatException);
  });
}
