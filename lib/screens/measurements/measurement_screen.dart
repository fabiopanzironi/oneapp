import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../app/app_colors.dart';
import '../../models/measurement.dart';
import '../../models/measurement_goal.dart';
import '../../services/settings/measurement_goal_settings.dart';
import 'measurement_goal_dialog.dart';
import '../../services/database/measurement_repository.dart';
import '../../services/database/database_helper.dart';
import '../../widgets/common/oneapp_top_header.dart';
import 'measurement_chart.dart';
import 'measurement_editor.dart';
import 'measurement_export.dart';

part 'measurement_history.dart';

IconData _measurementIcon(MeasurementKind kind) => switch (kind) {
  MeasurementKind.weight => Icons.monitor_weight_outlined,
  MeasurementKind.pressure => Icons.monitor_heart_outlined,
  MeasurementKind.heartRate => Icons.favorite_border,
  MeasurementKind.body => Icons.straighten,
  MeasurementKind.temperature => Icons.thermostat_outlined,
  MeasurementKind.custom => Icons.tune,
};

class MeasurementsScreen extends StatefulWidget {
  const MeasurementsScreen({super.key});
  @override
  State<MeasurementsScreen> createState() => _MeasurementsScreenState();
}

class _MeasurementsScreenState extends State<MeasurementsScreen> {
  List<Measurement> _items = [];
  Map<String, MeasurementGoal> _goals = {};
  bool _loading = true, _failed = false;
  int _loadVersion = 0;

  @override
  void initState() {
    super.initState();
    DatabaseHelper.instance.dbChangeNotifier.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    DatabaseHelper.instance.dbChangeNotifier.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final version = ++_loadVersion;
    try {
      final rows = await MeasurementRepository.instance.all();
      final goals = await MeasurementGoalSettings.load();
      if (mounted && version == _loadVersion)
        setState(() {
          _items = rows;
          _goals = goals;
          _loading = false;
          _failed = false;
        });
    } catch (_) {
      if (mounted && version == _loadVersion)
        setState(() {
          _loading = false;
          _failed = true;
        });
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) await _load();
  }

  Future<void> _editWeightGoal() async {
    final key = MeasurementGoal.keyFor(MeasurementKind.weight);
    if (await _editGoal(
          context,
          key,
          MeasurementKind.weight,
          'kg',
          _goals[key],
        ) &&
        mounted) {
      await _load();
    }
  }

  Future<void> _export() async {
    try {
      await MeasurementExport.shareCsv(_items);
    } catch (_) {
      if (mounted) _showMeasurementError(context, 'Esportazione non riuscita.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final weight = _items
        .where((m) => m.kind == MeasurementKind.weight)
        .toList();
    final latest = weight.isEmpty ? null : weight.first;
    final goal = _goals[MeasurementGoal.keyFor(MeasurementKind.weight)];
    return Scaffold(
      appBar: OneAppTopHeader(
        actions: [
          if (!kIsWeb && _items.isNotEmpty)
            IconButton(
              tooltip: 'Esporta tutte le misurazioni',
              icon: const Icon(Icons.download_outlined),
              onPressed: _export,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
          ? Center(
              child: TextButton(
                onPressed: _load,
                child: const Text('Caricamento non riuscito. Riprova'),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        const Text(
                          'Misurazioni',
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                            color: kAppPrimary,
                          ),
                        ),
                        const Text(
                          'Registro delle tue misurazioni',
                          style: TextStyle(color: Colors.blueGrey),
                        ),
                        const SizedBox(height: 16),
                        InkWell(
                          borderRadius: BorderRadius.circular(15),
                          onTap: () => _open(
                            const MeasurementHistoryScreen(
                              kind: MeasurementKind.weight,
                            ),
                          ),
                          child: _MeasurementSummary(
                            label: 'Ultimo peso registrato',
                            latest: latest,
                            data: weight,
                            goal: goal,
                            onEditGoal: _editWeightGoal,
                            prior: weight.length > 1 ? weight[1] : null,
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Tipi di misurazione',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final columns = constraints.maxWidth < 280 ? 1 : 2;
                            return GridView.count(
                              crossAxisCount: columns,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              mainAxisExtent: 82,
                              children: [
                                for (final kind in MeasurementKind.values)
                                  _MeasurementKindTile(
                                    kind: kind,
                                    onTap: () => _open(
                                      MeasurementHistoryScreen(kind: kind),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                _MeasurementAddButton(
                  onPressed: () => _open(const MeasurementEditor()),
                ),
              ],
            ),
    );
  }
}

class _MeasurementKindTile extends StatelessWidget {
  final MeasurementKind kind;
  final VoidCallback onTap;
  const _MeasurementKindTile({required this.kind, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: kind == MeasurementKind.weight ? kAppAccentSoft : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: Colors.blueGrey.shade100),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(_measurementIcon(kind), color: kAppPrimary),
            const SizedBox(height: 5),
            Flexible(
              child: Text(
                kind.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _MeasurementSummary extends StatelessWidget {
  final String label;
  final Measurement? latest;
  final List<Measurement> data;
  final MeasurementGoal? goal;
  final Measurement? prior;
  final Measurement? beforePeriod;
  final VoidCallback? onEditGoal;
  const _MeasurementSummary({
    required this.label,
    required this.latest,
    required this.data,
    this.goal,
    this.prior,
    this.beforePeriod,
    this.onEditGoal,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFF4F8FC),
      border: Border.all(color: Colors.blueGrey.shade100),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: const TextStyle(color: Colors.blueGrey)),
        const SizedBox(height: 5),
        Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              latest?.displayValue ?? '—',
              style: const TextStyle(
                fontSize: 34,
                color: kAppPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (latest != null && prior != null)
              _MeasurementVariation(item: latest!, previous: prior, goal: goal),
          ],
        ),
        if (latest != null)
          Text(
            DateFormat('dd/MM/yyyy · HH:mm').format(latest!.recordedAt),
            style: const TextStyle(color: Colors.blueGrey),
          ),
        if (onEditGoal != null)
          TextButton(
            onPressed: onEditGoal,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              alignment: Alignment.centerLeft,
            ),
            child: Row(
              children: [
                const Icon(Icons.track_changes_outlined, size: 20),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    goal == null
                        ? 'Imposta obiettivo'
                        : 'Obiettivo personale: ${Measurement.formatNumber(goal!.value)}${goal!.secondValue == null ? '' : '/${Measurement.formatNumber(goal!.secondValue!)}'} ${latest?.unit ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.edit_outlined, size: 18),
              ],
            ),
          ),
        MeasurementChart(items: data, goal: goal, previous: beforePeriod),
      ],
    ),
  );
}

class _MeasurementAddButton extends StatelessWidget {
  final VoidCallback onPressed;
  const _MeasurementAddButton({required this.onPressed});

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF1565C0),
        minimumSize: const Size.fromHeight(46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: const Icon(Icons.add),
      label: const Text('Nuova misurazione'),
    ),
  );
}

void _showMeasurementError(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

Future<bool> _editGoal(
  BuildContext context,
  String key,
  MeasurementKind kind,
  String unit,
  MeasurementGoal? current,
) async {
  final answer = await editMeasurementGoal(
    context,
    kind: kind,
    unit: unit,
    current: current,
  );
  if (answer == null || !context.mounted) return false;
  try {
    await MeasurementGoalSettings.save(key, answer.goal);
    return true;
  } catch (_) {
    if (context.mounted)
      _showMeasurementError(context, 'Salvataggio obiettivo non riuscito.');
    return false;
  }
}

class _MeasurementVariation extends StatelessWidget {
  final Measurement item;
  final Measurement? previous;
  final MeasurementGoal? goal;
  const _MeasurementVariation({required this.item, this.previous, this.goal});
  String _signed(double n) =>
      '${n > 0 ? '+' : ''}${Measurement.formatNumber(double.parse(n.toStringAsFixed(4)))}';

  @override
  Widget build(BuildContext context) {
    final trend = MeasurementGoal.trend(item, previous, goal);
    final color = measurementTrendColor(trend);
    final delta = previous == null ? null : item.value - previous!.value;
    final second = item.secondValue == null || previous?.secondValue == null
        ? null
        : item.secondValue! - previous!.secondValue!;
    return Semantics(
      label: measurementTrendLabel(trend),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 10, color: color),
          if (delta != null) ...[
            const SizedBox(width: 4),
            Text(
              '${_signed(delta)}${second == null ? '' : '/${_signed(second)}'} ${item.unit}',
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
