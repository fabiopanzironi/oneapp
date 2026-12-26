import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../app/app_colors.dart';
import '../../models/tasklist.dart';
import '../../services/assets/asset_image_catalog.dart';
import '../../widgets/attivita/attivita_image_picker.dart';
import '../../widgets/common/oneapp_top_header.dart';

/// The selected photo/asset retains its original colors. The foreground color
/// applies to text and vector icons, without tinting multicolored images.
class TasklistImage extends StatelessWidget {
  const TasklistImage({super.key, required this.path, required this.color, this.size = 44});
  final String? path;
  final Color color;
  final double size;
  @override Widget build(BuildContext context) {
    Widget fallback() => Icon(Icons.checklist, size: size * .8, color: color);
    Widget image;
    final value = path;
    if (value == null || value.isEmpty) image = fallback();
    else if (AssetImageCatalog.isAssetPath(value)) {
      image = Image.asset(AssetImageCatalog.normalizePath(value), fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => fallback());
    } else if (kIsWeb) {
      image = Image.network(value, fit: BoxFit.contain, errorBuilder: (_, __, ___) => fallback());
    } else {
      image = Image.file(File(value), fit: BoxFit.contain, errorBuilder: (_, __, ___) => fallback());
    }
    return SizedBox(width: size, height: size, child: Center(child: image));
  }
}

class CompactTasklistCard extends StatelessWidget {
  const CompactTasklistCard({super.key, required this.list, this.onTap, this.onLongPress, this.onRestore, this.onActions});
  final AinappTasklist list;
  final VoidCallback? onTap, onLongPress, onRestore, onActions;
  @override Widget build(BuildContext context) {
    final background = Color(list.backgroundColor);
    final foreground = Color(list.foregroundColor);
    final iconColor = list.foregroundColor == AinappTasklist.defaultForeground ? const Color(0xFF1565C0) : foreground;
    final border = list.backgroundColor == AinappTasklist.defaultBackground ? Colors.grey.shade300 : background;
    return Card(
      color: background, surfaceTintColor: Colors.transparent, elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: border)),
      child: InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, onLongPress: onLongPress,
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 14), child: Row(children: [
          TasklistImage(path: list.imagePath, color: iconColor), const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(list.title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, color: foreground, decoration: list.completed ? TextDecoration.lineThrough : null, decorationColor: foreground)),
            const SizedBox(height: 4), Text(DateFormat('dd/MM/yyyy · HH:mm').format(list.createdAt), style: TextStyle(fontSize: 12.5, color: list.foregroundColor == AinappTasklist.defaultForeground && list.backgroundColor == AinappTasklist.defaultBackground ? Colors.grey.shade700 : foreground)),
          ])),
          if (onRestore != null) IconButton(onPressed: onRestore, icon: Icon(Icons.restore, color: iconColor), tooltip: 'Ripristina'),
          if (onActions != null) IconButton(onPressed: onActions, icon: Icon(Icons.more_vert, color: iconColor), tooltip: 'Azioni tasklist'),
        ])),
      ),
    );
  }
}

class TasklistAppearanceScreen extends StatefulWidget {
  const TasklistAppearanceScreen({super.key, required this.list});
  final AinappTasklist list;
  @override State<TasklistAppearanceScreen> createState() => _TasklistAppearanceScreenState();
}
class _TasklistAppearanceScreenState extends State<TasklistAppearanceScreen> {
  late AinappTasklist _draft;
  static const _backgrounds = [0xFFFFFFFF, 0xFFE3F2FD, 0xFFE8F5E9, 0xFFFFF3E0, 0xFFFCE4EC, 0xFFEDE7F6];
  static const _foregrounds = [0xFF212121, 0xFF0D47A1, 0xFF1B5E20, 0xFF8D4B0B, 0xFFAD1457, 0xFF512DA8];
  @override void initState() {super.initState(); _draft=widget.list;}
  double get _contrast {
    final a = Color(_draft.backgroundColor).computeLuminance();
    final b = Color(_draft.foregroundColor).computeLuminance();
    return ((a>b?a:b)+.05)/((a>b?b:a)+.05);
  }
  void _pickImage() => AttivitaImagePicker(imagePath: _draft.imagePath, maxImageSize: 800, onChanged: (value) {
    if(mounted) setState(() => _draft=_draft.copyWith(imagePath:value, clearImage:value==null));
  }).show(context);
  Widget _palette(List<int> colors, bool bg) => Wrap(spacing: 12, runSpacing: 12, children: [for(final value in colors)
    Semantics(button:true, selected: value==(bg?_draft.backgroundColor:_draft.foregroundColor), label: 'Colore ${_hex(value)}', child: InkWell(borderRadius: BorderRadius.circular(10), onTap: () => setState(() => _draft=bg?_draft.copyWith(backgroundColor:value):_draft.copyWith(foregroundColor:value)), child: Container(width: 42, height: 42, decoration: BoxDecoration(color: Color(value), borderRadius: BorderRadius.circular(10), border: Border.all(color:value==(bg?_draft.backgroundColor:_draft.foregroundColor)?kAppPrimary:Colors.grey.shade300,width:value==(bg?_draft.backgroundColor:_draft.foregroundColor)?2:1)), child: value==(bg?_draft.backgroundColor:_draft.foregroundColor)?Icon(Icons.check,color:Color(value).computeLuminance()>.45?kAppPrimary:Colors.white):null)))
  ]);
  String _hex(int value) => (value & 0xFFFFFF).toRadixString(16).padLeft(6,'0').toUpperCase();
  Future<void> _custom() async {
    var bg = _hex(_draft.backgroundColor), fg = _hex(_draft.foregroundColor);
    final form=GlobalKey<FormState>();
    String? validate(String? value)=>RegExp(r'^#?[0-9a-fA-F]{6}$').hasMatch(value?.trim()??'')?null:'Inserisci 6 cifre esadecimali';
    final chosen=await showDialog<(int,int)>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Altri colori'),content:SingleChildScrollView(child:Form(key:form, child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextFormField(initialValue:bg,decoration:const InputDecoration(labelText:'Colore sfondo',prefixText:'#'),validator:validate,onChanged:(v)=>bg=v),
      TextFormField(initialValue:fg,decoration:const InputDecoration(labelText:'Colore testo e icone',prefixText:'#'),validator:validate,onChanged:(v)=>fg=v),
    ]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annulla')),FilledButton(onPressed:(){if(form.currentState!.validate())Navigator.pop(ctx,(0xFF000000|int.parse(bg.trim().replaceAll('#',''),radix:16),0xFF000000|int.parse(fg.trim().replaceAll('#',''),radix:16)));},child:const Text('Conferma'))]));
    if(chosen!=null&&mounted)setState(()=>_draft=_draft.copyWith(backgroundColor:chosen.$1,foregroundColor:chosen.$2));
  }
  @override Widget build(BuildContext context) => Scaffold(backgroundColor:Colors.white,appBar:const OneAppTopHeader(),body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
    const Text('Personalizza tasklist',style:TextStyle(fontSize:23,fontWeight:FontWeight.w700,color:kAppPrimary)),const SizedBox(height:12),
    const Text('Anteprima',style:TextStyle(fontWeight:FontWeight.w600)),const SizedBox(height:10),CompactTasklistCard(list:_draft),const SizedBox(height:8),
    _appearanceRow(TasklistImage(path:_draft.imagePath,color:Color(_draft.foregroundColor),size:38),'Cambia immagine',_pickImage),
    const SizedBox(height:24),const Text('Colore di sfondo',style:TextStyle(fontWeight:FontWeight.w700,fontSize:15)),const SizedBox(height:12),_palette(_backgrounds,true),
    const SizedBox(height:24),const Text('Colore del testo e delle icone',style:TextStyle(fontWeight:FontWeight.w700,fontSize:15)),const SizedBox(height:12),_palette(_foregrounds,false),
    const SizedBox(height:24),_appearanceRow(const Icon(Icons.tune,color:kAppPrimary),'Altri colori',_custom),
    const SizedBox(height:12),TextButton(onPressed:()=>setState(()=>_draft=_draft.copyWith(backgroundColor:AinappTasklist.defaultBackground,foregroundColor:AinappTasklist.defaultForeground)),child:const Text('Ripristina colori predefiniti')),
    if(_contrast<4.5)const Padding(padding:EdgeInsets.symmetric(vertical:8),child:Text('Il contrasto è troppo basso. Scegli colori più leggibili.',style:TextStyle(color:kAppDanger))),
    const SizedBox(height:8),SizedBox(height:48,child:FilledButton(onPressed:_contrast>=4.5?()=>Navigator.pop(context,_draft):null,child:const Text('Salva personalizzazione'))),
  ])));
}
Widget _appearanceRow(Widget leading,String title,VoidCallback onTap)=>Card(color:Colors.white,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12),side:BorderSide(color:Colors.grey.shade300)),child:ListTile(leading:leading,title:Text(title,style:const TextStyle(fontWeight:FontWeight.w600)),trailing:const Icon(Icons.chevron_right,color:kAppPrimary),onTap:onTap));
