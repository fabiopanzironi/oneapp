import 'package:flutter/material.dart';

import '../../app/app_colors.dart';
import '../../services/settings/navigation_settings.dart';
import '../../widgets/common/oneapp_top_header.dart';
import '../home/section_navigation.dart';
import '../../widgets/common/section_icon.dart';
import 'feature_icons_screen.dart';
import '../../widgets/common/compact_confirmation.dart';

class FeaturesScreen extends StatefulWidget {
  const FeaturesScreen({super.key});
  @override
  State<FeaturesScreen> createState() => _FeaturesScreenState();
}

class _FeaturesScreenState extends State<FeaturesScreen> {
  late final List<AppSection> _order;
  late final Set<AppSection> _enabled;
  late final Map<AppSection, String> _labels;
  late final Map<AppSection, String> _icons;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final config = NavigationSettings.instance.config.value;
    _order = config.order.where((s) => s != AppSection.dashboard).toList();
    _enabled = {...config.enabled};
    _labels = {...config.labels};
    _icons = {...config.icons};
  }

  String _label(AppSection section) => _labels[section] ?? section.label;

  Future<void> _rename(AppSection section) async {
    if (_saving) return;
    var proposed = _label(section);
    final form = GlobalKey<FormState>();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rinomina funzionalità'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nome originale: ${section.label}',
                style: const TextStyle(color: Colors.blueGrey),
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: proposed,
                autofocus: true,
                maxLength: NavigationConfig.maxLabelLength,
                decoration: const InputDecoration(
                  labelText: 'Nome personalizzato',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => proposed = v,
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Inserisci un nome' : null,
                onFieldSubmitted: (_) {
                  if (form.currentState!.validate()) {
                    Navigator.pop(ctx, proposed.trim());
                  }
                },
              ),
            ],
          ),
        ),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, section.label),
            child: const Text('Ripristina nome'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(ctx, proposed.trim());
              }
            },
            child: const Text('Conferma'),
          ),
        ],
      ),
    );
    if (!mounted || value == null) return;
    setState(() {
      if (value == section.label) {
        _labels.remove(section);
      } else {
        _labels[section] = value;
      }
    });
  }

  Future<void> _chooseIcons(AppSection section) async {
    if (_saving) return;
    final result = await Navigator.of(context).push<Map<AppSection, String>>(
      MaterialPageRoute(
        builder: (_) => FeatureIconsScreen(
          config: NavigationConfig(
            _order,
            _enabled,
            labels: _labels,
            icons: _icons,
          ),
          focus: section,
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _icons
        ..clear()
        ..addAll(result);
    });
  }

  Widget _tile(AppSection s, {int? index}) {
    final fixed = s == AppSection.dashboard;
    final label = _label(s);
    return Card(
      key: ValueKey('tile-${s.name}'),
      elevation: 0,
      color: fixed ? kAppAccentSoft : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.blueGrey.shade100),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        minLeadingWidth: 32,
        horizontalTitleGap: 6,
        leading: IconButton(
          tooltip: 'Personalizza icona ${s.label}',
          onPressed: _saving ? null : () => _chooseIcons(s),
          icon: SectionIcon(
            section: s,
            assetPath: _icons[s],
            size: 34,
            color: kAppPrimary,
          ),
        ),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        onTap: _saving ? null : () => _rename(s),
        subtitle: fixed
            ? Text(
                label == s.label
                    ? 'Sempre visibile · fissa'
                    : 'Sempre visibile · fissa\nNome originale: ${s.label}',
              )
            : label == s.label
            ? null
            : Text('Nome originale: ${s.label}'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Rinomina ${s.label}',
              visualDensity: VisualDensity.compact,
              onPressed: _saving ? null : () => _rename(s),
              icon: const Icon(
                Icons.edit_outlined,
                size: 20,
                color: Colors.blueGrey,
              ),
            ),
            if (!fixed)
              ReorderableDragStartListener(
                index: index!,
                enabled: !_saving,
                child: const Tooltip(
                  message: 'Trascina per riordinare',
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                    child: Icon(Icons.drag_handle, color: Colors.blueGrey),
                  ),
                ),
              ),
            Switch(
              value: _enabled.contains(s),
              onChanged: fixed || _saving
                  ? null
                  : (v) => setState(() {
                      if (v) {
                        _enabled.add(s);
                      } else {
                        _enabled.remove(s);
                      }
                    }),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await NavigationSettings.instance.save(
        NavigationConfig(_order, _enabled, labels: _labels, icons: _icons),
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Salvataggio non riuscito. Riprova.')),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = NavigationConfig(
      _order,
      _enabled,
      labels: _labels,
      icons: _icons,
    );
    return Scaffold(
      appBar: const OneAppTopHeader(showSettings: false),
      backgroundColor: Colors.white,
      body: CompactConfirmation(
        onConfirm: _saving ? null : _save,
        child: SafeArea(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.all(16),
            buildDefaultDragHandles: false,
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Funzionalità',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: kAppPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                const Text('Personalizza nome, icona, ordine e visibilità.'),
                const SizedBox(height: 12),
                const ListTile(
                  tileColor: Color(0xFFF0F4F8),
                  title: Text(
                    'Tocca l’icona per cambiarla. Trascina le maniglie per riordinare.',
                  ),
                ),
                const SizedBox(height: 12),
                _tile(AppSection.dashboard),
              ],
            ),
            itemCount: _order.length,
            itemBuilder: (_, i) => _tile(_order[i], index: i),
            onReorder: (oldIndex, newIndex) {
              if (_saving) return;
              setState(() {
                if (newIndex > oldIndex) newIndex--;
                _order.insert(newIndex, _order.removeAt(oldIndex));
              });
            },
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                const Text(
                  'Anteprima della barra',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.blueGrey.shade100),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SectionNavigation(
                      config: draft,
                      selected: AppSection.dashboard,
                    ),
                  ),
                ),
                if (draft.overflow.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'In Altro',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final section in draft.overflow)
                        Chip(
                          avatar: SectionIcon(
                            section: section,
                            assetPath: draft.iconFor(section),
                            size: 18,
                          ),
                          label: Text(draft.labelFor(section)),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
