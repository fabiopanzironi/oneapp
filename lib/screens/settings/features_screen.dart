import 'package:flutter/material.dart';
import '../../app/app_colors.dart';
import '../../services/settings/navigation_settings.dart';
import '../../widgets/common/oneapp_top_header.dart';

class FeaturesScreen extends StatefulWidget {
  const FeaturesScreen({super.key});
  @override
  State<FeaturesScreen> createState() => _FeaturesScreenState();
}
class _FeaturesScreenState extends State<FeaturesScreen> {
  late final List<AppSection> _order;
  late final Set<AppSection> _enabled;
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    final config = NavigationSettings.instance.config.value;
    _order = config.order.where((s) => s != AppSection.dashboard).toList();
    _enabled = {...config.enabled};
  }
  Widget _tile(AppSection s, {int? index}) {
    final fixed = s == AppSection.dashboard;
    final tile = Card(
      key: ValueKey('tile-${s.name}'),
      elevation: 0,
      color: fixed ? kAppAccentSoft : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.blueGrey.shade100)),
      child: ListTile(
        leading: Icon(s.icon, color: kAppPrimary),
        title: Text(s.label, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: fixed ? const Text('Sempre visibile · fissa') : null,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (!fixed) const Icon(Icons.swap_vert, color: Colors.blueGrey),
          Switch(value: _enabled.contains(s), onChanged: fixed || _saving ? null : (v) => setState(() { if (v) { _enabled.add(s); } else { _enabled.remove(s); } })),
        ]),
      ),
    );
    return fixed ? tile : ReorderableDelayedDragStartListener(key: ValueKey(s), index: index!, enabled: !_saving, child: tile);
  }
  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await NavigationSettings.instance.save(NavigationConfig(_order, _enabled));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Salvataggio non riuscito. Riprova.')));
    } finally { if (mounted) setState(() => _saving = false); }
  }
  @override
  Widget build(BuildContext context) {
    final visible = NavigationConfig(_order, _enabled).visible;
    return Scaffold(appBar: const OneAppTopHeader(), backgroundColor: Colors.white,
      body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Funzionalità', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: kAppPrimary)),
        const SizedBox(height: 8), const Text('Personalizza la barra in basso.'), const SizedBox(height: 12),
        const ListTile(tileColor: Color(0xFFF0F4F8), leading: Icon(Icons.swap_vert, color: kAppPrimary), title: Text('Tieni premuta una sezione per cambiarne la posizione.')),
        const SizedBox(height: 12), _tile(AppSection.dashboard),
        ReorderableListView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), buildDefaultDragHandles: false, itemCount: _order.length,
          itemBuilder: (_, i) => _tile(_order[i], index: i),
          onReorder: (oldIndex, newIndex) => setState(() { if (newIndex > oldIndex) newIndex--; _order.insert(newIndex, _order.removeAt(oldIndex)); })),
        const SizedBox(height: 16), const Text('Anteprima della barra', style: TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 8),
        Container(padding: const EdgeInsets.symmetric(vertical: 12), decoration: BoxDecoration(border: Border.all(color: Colors.blueGrey.shade100), borderRadius: BorderRadius.circular(12)), child: Row(children: [for (final section in visible) Expanded(child: Column(children: [Icon(section.icon, color: kAppPrimary), const SizedBox(height: 5), FittedBox(child: Text(section.label, style: const TextStyle(fontSize: 12))) ]))])),
        const SizedBox(height: 24), FilledButton(onPressed: _saving ? null : _save, child: const Text('Salva configurazione')),
      ]))),
    );
  }
}
