import 'package:flutter/material.dart';
import '../../services/database/database_helper.dart';

class ActivityReference extends StatefulWidget {
  final TextEditingController controller;
  const ActivityReference({super.key, required this.controller});
  @override State<ActivityReference> createState() => _ActivityReferenceState();
}
class _ActivityReferenceState extends State<ActivityReference> {
  List<String> _refs = [];
  @override void initState() {super.initState(); _load();}
  Future<void> _load() async {
    List<String> values=[];
    try {
    final all = await DatabaseHelper.instance.getAllScadenze();
    final names = <String,String>{};
    for(final a in all) {
      final value = a.riferimento?.trim() ?? '';
      if(value.isNotEmpty) names.putIfAbsent(value.toLowerCase(), () => value);
    }
    values=names.values.toList()..sort();
    } catch (_) {}
    if(mounted) setState(() => _refs=values);
  }
  Future<void> _choose() async {
    final selected = await showModalBottomSheet<String>(context: context, builder:(ctx) => SafeArea(
      child: ListView(shrinkWrap:true, children:[
        const ListTile(title:Text('Riferimenti', style:TextStyle(fontWeight:FontWeight.bold))),
        ListTile(leading:const Icon(Icons.clear), title:const Text('Nessun riferimento'), onTap:()=>Navigator.pop(ctx,'')),
        for(final name in _refs) ListTile(title:Text(name),onTap:()=>Navigator.pop(ctx,name)),
      ]),
    ));
    if(mounted && selected != null) widget.controller.text = selected;
  }
  @override Widget build(BuildContext context) => Padding(
    padding:const EdgeInsets.only(bottom:14),
    child:TextFormField(controller:widget.controller, textCapitalization:TextCapitalization.words,
      decoration:InputDecoration(labelText:'Riferimento (facoltativo)', hintText:'Persona, immobile, progetto…',
        border:OutlineInputBorder(borderRadius:BorderRadius.circular(10)),
        suffixIcon:IconButton(tooltip:'Riferimenti esistenti', onPressed:_choose, icon:const Icon(Icons.keyboard_arrow_down))),
    ),
  );
}
