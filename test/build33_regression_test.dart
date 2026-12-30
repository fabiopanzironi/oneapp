import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ainapp/models/scadenza.dart';
import 'package:ainapp/models/tasklist.dart';
import 'package:ainapp/services/backup/activity_backup_codec.dart';
import 'package:ainapp/utils/attivita_form_utils.dart';
import 'package:ainapp/widgets/common/compact_confirmation.dart';
import 'dart:convert';

Scadenza example() => Scadenza(id:1,titolo:'Bolletta luce',categoria:'Luce',riferimento:'Merolli',
  importo:95,isEntrata:true,periodicita:'Bimestrale',dataScadenza:DateTime(2026,12,30,8,30),
  svegliaAttiva:true,oraSveglia:'08:30',eseguita:true,attiva:true,
  importoPagato:95,dataPagamento:DateTime(2026,12,18),allegatoPath:'ricevuta.pdf');

void main(){
 test('Pagamenti e riferimenti sopravvivono al round trip DB e backup',(){
   final s=example();
   final restored=Scadenza.fromMap(s.toMap());
   expect(restored.riferimento,'Merolli');
   expect(restored.pagamentoRegistrato,true);
   expect(restored.importoPagato,95);
   expect(restored.dataPagamento,DateTime(2026,12,18));
   final backup=ActivityBackupCodec.decode(jsonEncode([s.toMap()])).single;
   expect(backup.riferimento,'Merolli');
   expect(backup.importoPagato,95);
   expect(backup.allegatoPath,'ricevuta.pdf');
 });
 test('Rimuovere importo o duplicare non copia un pagamento',(){
   final s=example();
   expect(s.copyWith(clearImporto:true).pagamentoRegistrato,false);
   expect(s.copyWith(clearId:true).dataPagamento,isNull);
   expect(s.copyWith(clearId:true).riferimento,'Merolli');
   expect(s.copyWith(clearPagamento:true).importoPagato,isNull);
   expect(parseAttivitaImporto('NaN'),isNull);
   expect(parseAttivitaImporto('-1'),isNull);
   expect(parseAttivitaImporto('95,00'),95);
 });
 test('Spostamento data conserva l’orario originario',(){
   final base=example();
   final moved=base.copyWith(dataScadenza:DateTime(2027,1,1,8,30));
   expect(moved.oraSveglia,'08:30');
   expect(moved.dataScadenza.hour,8);
   expect(moved.importoPagato,95);
 });
 test('Disattiva solo sveglie già trascorse, incluse quelle di oggi',(){
   final active=example().copyWith(eseguita:false);
   expect(active.hasExpiredAlarm(DateTime(2026,12,30,8,29)),false);
   expect(active.hasExpiredAlarm(DateTime(2026,12,30,8,30)),true);
   expect(active.copyWith(svegliaAttiva:false).hasExpiredAlarm(DateTime(2026,12,31)),false);
   expect(example().hasExpiredAlarm(DateTime(2026,12,31)),false);
 });
 test('Tasklist con zero voci rimane da eseguire',(){
   final empty=AinappTasklist(title:'Lista',createdAt:DateTime(2026),items:const[]);
   final recovered=AinappTasklist.fromMap(empty.toMap());
   expect(recovered.items,isEmpty);
   expect(recovered.completed,false);
 });
 testWidgets('Conferma fisso e a tutta larghezza', (tester) async{
   var pressed=false;
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:CompactConfirmation(
      onConfirm:()=>pressed=true,
      child:ListView(children:List.generate(30,(i)=>SizedBox(height:70,child:Text('Campo $i')))),
   ))));
   final button=find.widgetWithText(FilledButton,'Conferma');
   expect(button,findsOneWidget);
   expect(tester.getSize(button).width,greaterThan(tester.getSize(find.byType(Scaffold)).width - 40));
   expect(tester.getCenter(button).dx,closeTo(tester.getSize(find.byType(Scaffold)).width/2,1));
   await tester.tap(button);
   expect(pressed,isTrue);
 });
}
