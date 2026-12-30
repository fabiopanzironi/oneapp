import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../models/scadenza.dart';
import '../../app/app_colors.dart';
import '../../services/database/database_helper.dart';
import '../../services/categories/category_service.dart';
import '../../services/attachments/allegato_attivita_helper.dart';
import '../../widgets/common/oneapp_top_header.dart';
import '../modifica_scadenza/modifica_scadenza_screen.dart';
import 'dashboard_category_filter.dart';

class ActivityReport extends StatefulWidget {
  final String query;
  final Set<String> dashboardCategories;
  const ActivityReport({super.key, required this.query, this.dashboardCategories = const {}});
  @override State<ActivityReport> createState()=>_ActivityReportState();
}
class _ActivityReportState extends State<ActivityReport> {
  List<Scadenza> _all = [];
  final Map<String,String> _descriptions={};
  bool _loading = true, _exporting = false;
  String? _category,_reference;
  String _direction='Tutte', _status='Tutti';
  DateTimeRange? _period;
  bool _paymentDate=false;
  final _money=NumberFormat.currency(locale:'it_IT',symbol:'€');
  final _date=DateFormat('dd/MM/yyyy');
  @override void initState(){super.initState();_load();}
  Future<void> _load() async {
    try {
      final values = await DatabaseHelper.instance.getAllScadenze();
      final names=values.map((s)=>s.categoria).toSet();
      final desc=<String,String>{};
      for(final name in names) {desc[name]=await CategoryService.instance.getDescription(name);}
      if(mounted){_descriptions..clear()..addAll(desc);}
      if(mounted)setState((){_all=values.where((s)=>s.importo!=null && s.importo!.isFinite && s.importo!>=0).toList();_loading=false;});
    } catch(e) { if(mounted){setState(()=>_loading=false);ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Report non disponibile: $e')));} }
  }
  bool _matches(Scadenza s) {
    if (!matchesDashboardCategory(s.categoria, widget.dashboardCategories)) return false;
    final q=widget.query.trim().toLowerCase();
    return q.isEmpty || [s.titolo,s.categoria,_descriptions[s.categoria]??'',s.riferimento??'',s.note??''].any((v)=>v.toLowerCase().contains(q));
  }
  bool _fullyPaid(Scadenza s)=>s.pagamentoRegistrato && (s.importoPagato! * 100).round() >= (s.importo! * 100).round();
  List<Scadenza> get _results => _all.where((s) {
    if(!_matches(s) || (_category!=null&&s.categoria!=_category) || (_reference!=null&&s.riferimento!=_reference))return false;
    if(_direction=='Entrate'&&!s.isEntrata||_direction=='Uscite'&&s.isEntrata)return false;
    if(_status=='Regolati'&&!_fullyPaid(s)||_status=='Da regolare'&&_fullyPaid(s)||_status=='Eseguite'&&!s.eseguita||_status=='Da eseguire'&&s.eseguita)return false;
    final day=_paymentDate?s.dataPagamento:s.dataScadenza;
    if(_paymentDate&&day==null)return false;
    if(_period!=null && day!=null){
      final d=DateUtils.dateOnly(day); if(d.isBefore(_period!.start)||d.isAfter(_period!.end))return false;
    }
    return true;
  }).toList()..sort((a,b)=>b.dataScadenza.compareTo(a.dataScadenza));
  String _paymentLabel(Scadenza s)=>_fullyPaid(s)?(s.isEntrata?'Incassata':'Pagata'):s.pagamentoRegistrato?'Parziale':s.isEntrata?'Da ricevere':'Da pagare';
  Widget _totals(String label,List<Scadenza> values) {
    final planned=values.fold<int>(0,(a,s)=>a+(s.importo!*100).round());
    final paid=values.fold<int>(0,(a,s)=>a+(s.pagamentoRegistrato?(s.importoPagato!*100).round():0));
    final rest=values.fold<int>(0,(a,s){final n=(s.importo!*100).round()-(s.pagamentoRegistrato?(s.importoPagato!*100).round():0);return a+(n>0?n:0);});
    return Card(color:kAppAccentSoft,elevation:0,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(label,style:const TextStyle(color:kAppPrimary,fontWeight:FontWeight.bold)),
      Text(_money.format(planned/100),style:const TextStyle(color:kAppPrimary,fontSize:24,fontWeight:FontWeight.bold)),
      const Text('Totale previsto'),
      const SizedBox(height:8),
      Row(children:[Expanded(child:Text('Registrato: ${_money.format(paid/100)}',style:const TextStyle(color:Color(0xFF21854B),fontWeight:FontWeight.w700))),Expanded(child:Text('Residuo: ${_money.format(rest/100)}',style:const TextStyle(color:Color(0xFF9A5B00),fontWeight:FontWeight.w700)))])
    ])));
  }
  String _csv(Object? raw) {
    var value=(raw??'').toString();
    if(RegExp(r'^\s*[=+@\-]').hasMatch(value)) value="'$value";
    return '"${value.replaceAll('"','""')}"';
  }
  Future<void> _export(List<Scadenza> rows) async {
    if(_exporting||kIsWeb)return;
    setState(()=>_exporting=true);
    try {
      final lines=<List<Object?>>[
        ['Titolo','Categoria','Riferimento','Tipo','Scadenza','Importo previsto EUR','Importo registrato EUR','Data pagamento','Stato pagamento','Attività eseguita','Allegati'],
        for(final s in rows) [s.titolo,s.categoria,s.riferimento,s.isEntrata?'Entrata':'Uscita',_date.format(s.dataScadenza),s.importo!.toStringAsFixed(2).replaceAll('.',','),s.pagamentoRegistrato?s.importoPagato!.toStringAsFixed(2).replaceAll('.',','):'',s.dataPagamento==null?'':_date.format(s.dataPagamento!),_paymentLabel(s),s.eseguita?'Sì':'No',AllegatoAttivitaHelper.decodeAllegati(s.allegatoPath).length],
      ];
      final dir=await getTemporaryDirectory();
      final file=File('${dir.path}/ainapp_report_${DateTime.now().millisecondsSinceEpoch}.csv');
      await file.writeAsString('﻿${lines.map((r)=>r.map(_csv).join(';')).join('\r\n')}',flush:true);
      if(mounted)await Share.shareXFiles([XFile(file.path,mimeType:'text/csv')],subject:'Report Ainapp');
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Esportazione non riuscita: $e')));}
    finally{if(mounted)setState(()=>_exporting=false);}
  }
  @override Widget build(BuildContext context) {
    final rows=_results;
    final matches=_all.where(_matches).toList();
    final categories=matches.map((s)=>s.categoria).toSet().toList()..sort();
    final refs=matches.map((s)=>s.riferimento).whereType<String>().where((s)=>s.isNotEmpty).toSet().toList()..sort();
    final heading=widget.query.trim().isEmpty?'Report attività':'Report attività · ${widget.query}';
    return Scaffold(appBar:const OneAppTopHeader(),body:_loading?const Center(child:CircularProgressIndicator()):ListView(
      padding:const EdgeInsets.fromLTRB(16,12,16,24),children:[
        Text(heading,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:20,color:kAppPrimary)),
        const SizedBox(height:12),
        DropdownButtonFormField<String>(initialValue:categories.contains(_category)?_category:'',decoration:const InputDecoration(labelText:'Categoria',border:OutlineInputBorder()),
          items:[const DropdownMenuItem<String>(value:'',child:Text('Tutte le categorie')),for(final c in categories)DropdownMenuItem(value:c,child:Text(c))],onChanged:(v)=>setState(()=>_category=v==''?null:v)),
        const SizedBox(height:8),
        DropdownButtonFormField<String>(initialValue:refs.contains(_reference)?_reference:'',decoration:const InputDecoration(labelText:'Riferimento',border:OutlineInputBorder()),
          items:[const DropdownMenuItem<String>(value:'',child:Text('Tutti i riferimenti')),for(final r in refs)DropdownMenuItem(value:r,child:Text(r))],onChanged:(v)=>setState(()=>_reference=v==''?null:v)),
        SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Filtra per data del pagamento'),value:_paymentDate,onChanged:(v)=>setState(()=>_paymentDate=v)),
        Row(children:[Expanded(child:OutlinedButton.icon(icon:const Icon(Icons.date_range),label:Text(_period==null?'Tutto il periodo':'${_date.format(_period!.start)} – ${_date.format(_period!.end)}'),onPressed:()async{
          final range=await showDateRangePicker(context:context,firstDate:DateTime(1900),lastDate:DateTime(2100),initialDateRange:_period);if(mounted&&range!=null)setState(()=>_period=range);
        })),if(_period!=null)IconButton(icon:const Icon(Icons.close),onPressed:()=>setState(()=>_period=null))]),
        DropdownButtonFormField<String>(initialValue:_direction,decoration:const InputDecoration(labelText:'Tipo'),items:['Tutte','Entrate','Uscite'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>_direction=v!)),
        DropdownButtonFormField<String>(initialValue:_status,decoration:const InputDecoration(labelText:'Stato'),items:['Tutti','Regolati','Da regolare','Eseguite','Da eseguire'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>_status=v!)),
        const SizedBox(height:10),
        if(rows.any((s)=>s.isEntrata)) _totals('Entrate',rows.where((s)=>s.isEntrata).toList()),
        if(rows.any((s)=>!s.isEntrata)) _totals('Uscite',rows.where((s)=>!s.isEntrata).toList()),
        Text('${rows.length} attività con importo',style:const TextStyle(fontWeight:FontWeight.bold)),
        if(rows.isEmpty)const Padding(padding:EdgeInsets.all(16),child:Text('Nessuna attività con importo per questi filtri.')),
        for(final s in rows) Card(elevation:0,shape:RoundedRectangleBorder(side:BorderSide(color:Colors.grey.shade300),borderRadius:BorderRadius.circular(12)),child:ListTile(
          leading:Icon(s.isEntrata?Icons.south_west:Icons.north_east,color:kAppPrimary),
          title:Text('${s.titolo} · ${_money.format(s.importo)}',style:const TextStyle(fontWeight:FontWeight.bold)),
          subtitle:Text('${s.categoria} • ${s.riferimento??""}\n${_paymentLabel(s)} • ${_date.format(s.dataPagamento??s.dataScadenza)}${s.allegatoPath!=null?" • Allegati":""}'),
          trailing:const Icon(Icons.chevron_right),onTap:()async{await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>ModificaScadenzaScreen(scadenza:s)));if(mounted)await _load();}
        )),
        Align(alignment:Alignment.centerRight,child:FilledButton.icon(onPressed:rows.isEmpty||_exporting||kIsWeb?null:()=>_export(rows),icon:const Icon(Icons.download),label:const Text('Esporta report CSV'))),
      ]));
  }
}
