import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import '../../models/scadenza.dart';
import '../attachments/allegato_attivita_helper.dart';
import '../database/database_helper.dart';
import '../../screens/nuova_scadenza/nuova_scadenza_screen.dart';
import '../../screens/modifica_scadenza/modifica_scadenza_screen.dart';

class IncomingShare {
  static const channel=MethodChannel('ainapp/incoming_share');
  static bool get supported=>!kIsWeb&&defaultTargetPlatform==TargetPlatform.android;
  static bool _showing=false;
  static Future<void> drain(GlobalKey<NavigatorState> nav) async {
    if(!supported||_showing)return;
    final context=nav.currentState?.overlay?.context;
    if(context==null||!context.mounted)return;
    _showing=true;
    try {
      while(context.mounted){
        final batch=await channel.invokeListMethod<dynamic>('take')??[];
        if(batch.isEmpty)break;
        for(final raw in batch){
          if(!context.mounted)return;
          final map=Map<String,dynamic>.from(raw as Map);
          await _choose(context,map['text']?.toString()??'',(map['paths'] as List? ?? []).cast<String>(),(map['errors'] as List? ?? []).cast<String>());
        }
      }
    }catch(e){if(context.mounted)ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:Text('Importazione non riuscita: $e')));}
    finally{_showing=false;}
  }
  static Future<void> _choose(BuildContext context,String text,List<String> files,List<String> errors) async {
    try {
      final all=await DatabaseHelper.instance.getAllScadenze();
      if(!context.mounted)return;
      if(text.trim().isEmpty&&files.isEmpty){
        if(errors.isNotEmpty) await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Contenuto non importabile'),content:Text(errors.join('\n')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Chiudi'))]));
        return;
      }
      final choice=await showDialog<int>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Importa in Ainapp'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(text.trim().isNotEmpty)Text(text,maxLines:4,overflow:TextOverflow.ellipsis),
        for(final path in files)ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.attach_file),title:Text(p.basename(path),maxLines:1,overflow:TextOverflow.ellipsis)),
        if(errors.isNotEmpty)Text(errors.join('\n'),style:const TextStyle(color:Colors.orange)),
        const SizedBox(height:12),FilledButton.icon(onPressed:()=>Navigator.pop(ctx,-1),icon:const Icon(Icons.add),label:const Text('Nuova attività')),
        OutlinedButton.icon(onPressed:all.isEmpty?null:()=>Navigator.pop(ctx,-2),icon:const Icon(Icons.search),label:const Text('Attività esistente')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annulla'))]));
      if(choice==null||!context.mounted)return;
      Scadenza? target;
      if(choice==-2){
        target=await showDialog<Scadenza>(context:context,builder:(ctx){
          var q='';
          return StatefulBuilder(builder:(ctx,update)=>AlertDialog(title:const Text('Scegli attività'),content:SizedBox(width:330,height:400,child:Column(children:[
            TextField(onChanged:(v)=>update(()=>q=v.toLowerCase()),decoration:const InputDecoration(hintText:'Cerca titolo o categoria')),
            Expanded(child:ListView(children:[for(final s in all.where((s)=>s.titolo.toLowerCase().contains(q)||s.categoria.toLowerCase().contains(q)||(s.riferimento??'').toLowerCase().contains(q)))
              ListTile(title:Text(s.titolo),subtitle:Text('${s.categoria} • ${s.riferimento??""}'),onTap:()=>Navigator.pop(ctx,s))])),
          ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annulla'))]));
        });
        if(target==null||!context.mounted)return;
      }
      final capacity=AllegatoAttivitaHelper.maxAllegati-AllegatoAttivitaHelper.decodeAllegati(target?.allegatoPath).length;
      final imported=<String>[];
      if(files.length>capacity){
        if(!context.mounted)return;
        final accept=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Limite allegati'),content:Text('Puoi aggiungere $capacity allegati. Gli altri non verranno importati.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Annulla')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Continua'))]));
        if(accept!=true||!context.mounted)return;
      }
      for(final path in files.take(capacity<0?0:capacity)){
        try{imported.add(await AllegatoAttivitaHelper.importaFileCondiviso(path));}
        catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Allegato non importato: $e')));}
      }
      if(!context.mounted)return;
      if(text.trim().isEmpty&&imported.isEmpty)return;
      final result=await Navigator.of(context).push<bool>(MaterialPageRoute(builder:(_)=>target==null?
        NuovaScadenzaScreen(sharedText:text,sharedAttachments:imported):
        ModificaScadenzaScreen(scadenza:target!,sharedText:text,sharedAttachments:imported)));
      // Copies not confirmed in an activity are no longer needed.
      if(result!=true){
        final allAfter=await DatabaseHelper.instance.getAllScadenze(includeTrash:true);
        final used=allAfter.expand((s)=>AllegatoAttivitaHelper.decodeAllegati(s.allegatoPath)).toSet();
        for(final path in imported){if(!used.contains(path)){try{await File(path).delete();}catch(_){}}}
      }
    } finally {for(final path in files){try{await File(path).delete();}catch(_){}}}
  }
}
