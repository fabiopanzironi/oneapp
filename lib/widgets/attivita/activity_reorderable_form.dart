import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/settings/activity_field_order_settings.dart';

/// Dati del trascinamento disponibili solo dentro le sezioni mobili.
/// Il listener viene applicato all'intestazione, non ai controlli interni.
class ActivityFieldDragScope extends InheritedWidget {
  final int index;
  final bool enabled;

  const ActivityFieldDragScope({
    super.key,
    required this.index,
    required this.enabled,
    required super.child,
  });

  static ActivityFieldDragScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ActivityFieldDragScope>();

  @override
  bool updateShouldNotify(ActivityFieldDragScope oldWidget) =>
      index != oldWidget.index || enabled != oldWidget.enabled;
}

/// Immagine, titolo, data, orario, categoria e salvataggio non si spostano.
/// Le sezioni mobili si trascinano con una pressione lunga sull'intestazione.
class ActivityReorderableForm extends StatefulWidget {
  final Widget header;
  final Widget footer;
  final Map<ActivityFormField, Widget> fields;
  final bool enabled;

  const ActivityReorderableForm({
    super.key,
    required this.header,
    required this.footer,
    required this.fields,
    this.enabled = true,
  });

  @override
  State<ActivityReorderableForm> createState() => _ActivityReorderableFormState();
}

class _ActivityReorderableFormState extends State<ActivityReorderableForm> {
  List<ActivityFormField>? _order;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final order = await ActivityFieldOrderSettings.load();
      if (mounted) setState(() => _order = order);
    } catch (_) {
      if (!mounted) return;
      setState(() => _order = List.of(ActivityFieldOrderSettings.defaultOrder));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossibile leggere l’ordine dei campi.')),
      );
    }
  }

  Future<void> _persist(List<ActivityFormField> order) async {
    try {
      await ActivityFieldOrderSettings.save(order);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossibile salvare l’ordine dei campi.')),
        );
      }
    }
  }

  void _reorder(int oldIndex, int newIndex) {
    if (!widget.enabled) return;
    final next = ActivityFieldOrderSettings.move(_order!, oldIndex, newIndex);
    setState(() => _order = next);
    unawaited(_persist(next));
  }

  Widget _dragProxy(Widget child, int index, Animation<double> animation) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(animation.value);
        return Material(
          color: Colors.transparent,
          elevation: 8 * t,
          shadowColor: const Color(0x401565C0),
          borderRadius: BorderRadius.circular(12),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                width: 1.5,
                color: const Color(0xFF1565C0).withValues(alpha: t),
              ),
            ),
            child: child!,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    if (order == null) return const Center(child: CircularProgressIndicator());
    assert(ActivityFieldOrderSettings.defaultOrder.every(widget.fields.containsKey));
    return ReorderableListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      buildDefaultDragHandles: false,
      onReorder: _reorder,
      onReorderStart: (_) => unawaited(HapticFeedback.selectionClick()),
      proxyDecorator: _dragProxy,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widget.header,
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Tieni premuta una sezione per spostarla.',
              style: TextStyle(fontSize: 12, color: Color(0xFF60758D)),
            ),
          ),
        ],
      ),
      footer: widget.footer,
      children: [
        for (var index = 0; index < order.length; index++)
          ActivityFieldDragScope(
            key: ValueKey('activity-form-field-${order[index].name}'),
            index: index,
            enabled: widget.enabled,
            child: widget.fields[order[index]]!,
          ),
      ],
    );
  }
}
