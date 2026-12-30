part of 'measurement_screen.dart';

class MeasurementHistoryScreen extends StatefulWidget {
  final MeasurementKind kind;
  const MeasurementHistoryScreen({super.key, required this.kind});
  @override
  State<MeasurementHistoryScreen> createState() => _MeasurementHistoryState();
}

class _MeasurementHistoryState extends State<MeasurementHistoryScreen> {
  List<Measurement> _items = [];
  final Map<Measurement, Measurement?> _previousByItem = {};
  Map<String, MeasurementGoal> _goals = {};
  String? _series;
  int _days = 30;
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

  Map<String, Measurement> get _seriesOptions => {
    for (final item in _items.reversed) item.seriesKey: item,
  };

  List<Measurement> get _seriesItems => _items
      .where((item) => _series == null || item.seriesKey == _series)
      .toList();

  List<Measurement> get _filtered {
    final now = DateTime.now();
    final after = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: _days - 1));
    return _seriesItems
        .where((m) => _days == 0 || !m.recordedAt.isBefore(after))
        .toList();
  }

  Future<void> _load() async {
    final version = ++_loadVersion;
    try {
      final items = await MeasurementRepository.instance.all(kind: widget.kind);
      final goals = await MeasurementGoalSettings.load();
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _items = items;
        _goals = goals;
        final previousBySeries = <String, Measurement>{};
        _previousByItem.clear();
        for (final item in items.reversed) {
          _previousByItem[item] = previousBySeries[item.seriesKey];
          previousBySeries[item.seriesKey] = item;
        }
        if (_series == null || !_seriesOptions.containsKey(_series)) {
          _series = items.isEmpty ? null : items.first.seriesKey;
        }
        _loading = _failed = false;
      });
    } catch (_) {
      if (mounted && version == _loadVersion)
        setState(() {
          _loading = false;
          _failed = true;
        });
    }
  }

  Future<void> _edit([Measurement? item]) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MeasurementEditor(
          existing: item,
          initialKind: widget.kind,
          initialSeries: _seriesOptions[_series],
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _delete(Measurement item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elimina misurazione'),
        content: Text('Eliminare la registrazione ${item.displayValue}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted || item.id == null) return;
    try {
      await MeasurementRepository.instance.delete(item.id!);
      if (mounted) await _load();
    } catch (_) {
      if (mounted) _showMeasurementError(context, 'Eliminazione non riuscita.');
    }
  }

  Future<void> _export() async {
    try {
      await MeasurementExport.shareCsv(_filtered);
    } catch (_) {
      if (mounted) _showMeasurementError(context, 'Esportazione non riuscita.');
    }
  }

  String? get _goalKey =>
      widget.kind.named ? _series : MeasurementGoal.keyFor(widget.kind);
  MeasurementGoal? get _goal => _goals[_goalKey];

  Future<void> _editCurrentGoal() async {
    final key = _goalKey;
    if (key == null) return;
    final unit = _seriesOptions[_series]?.unit ?? widget.kind.unit;
    if (await _editGoal(context, key, widget.kind, unit, _goal) && mounted)
      await _load();
  }

  Measurement? _previous(Measurement item) => _previousByItem[item];

  Widget _entry(Measurement item) => Card(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: Colors.blueGrey.shade100),
    ),
    elevation: 0,
    child: ListTile(
      leading: Semantics(
        label: measurementTrendLabel(
          MeasurementGoal.trend(item, _previous(item), _goal),
        ),
        child: Icon(
          Icons.circle,
          size: 13,
          color: measurementTrendColor(
            MeasurementGoal.trend(item, _previous(item), _goal),
          ),
        ),
      ),
      title: Text(
        item.displayValue,
        style: const TextStyle(fontWeight: FontWeight.w700, color: kAppPrimary),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(DateFormat('dd/MM/yyyy · HH:mm').format(item.recordedAt)),
          if (_previous(item) != null)
            _MeasurementVariation(
              item: item,
              previous: _previous(item),
              goal: _goal,
            ),
          if (item.notes.isNotEmpty)
            Text(item.notes, maxLines: 2, overflow: TextOverflow.ellipsis),
          if (item.attachments.isNotEmpty)
            Text('${item.attachments.length} allegati'),
        ],
      ),
      onTap: () => _edit(item),
      trailing: PopupMenuButton<String>(
        tooltip: 'Azioni misurazione',
        onSelected: (action) {
          if (action == 'edit') {
            _edit(item);
          } else if (action == 'delete') {
            _delete(item);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Modifica')),
          PopupMenuItem(value: 'delete', child: Text('Elimina')),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final data = _filtered;
    final seriesOptions = _seriesOptions;
    return Scaffold(
      appBar: OneAppTopHeader(
        actions: [
          if (!kIsWeb && data.isNotEmpty)
            IconButton(
              tooltip: 'Esporta storico CSV',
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
                        Text(
                          widget.kind.label,
                          style: const TextStyle(
                            fontSize: 25,
                            color: kAppPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (widget.kind.named && seriesOptions.isNotEmpty) ...[
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: _series,
                            decoration: const InputDecoration(
                              labelText: 'Misurazione',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final entry in seriesOptions.entries)
                                DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(
                                    '${entry.value.name} (${entry.value.unit})',
                                  ),
                                ),
                            ],
                            onChanged: (v) => setState(() => _series = v),
                          ),
                          const SizedBox(height: 12),
                        ],
                        _MeasurementSummary(
                          label: 'Ultima misurazione nel periodo',
                          latest: data.isEmpty ? null : data.first,
                          data: data,
                          goal: _goal,
                          onEditGoal: _goalKey == null
                              ? null
                              : _editCurrentGoal,
                          prior: data.isEmpty ? null : _previous(data.first),
                          beforePeriod: data.isEmpty
                              ? null
                              : _previous(data.last),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final p in const [
                              (7, '7 giorni'),
                              (30, '30 giorni'),
                              (90, '3 mesi'),
                              (0, 'Tutto'),
                            ])
                              ChoiceChip(
                                label: Text(p.$2),
                                selected: _days == p.$1,
                                onSelected: (_) => setState(() => _days = p.$1),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Storico',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (data.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 22),
                            child: Center(
                              child: Text('Nessuna registrazione nel periodo'),
                            ),
                          ),
                        ...data.map(_entry),
                      ],
                    ),
                  ),
                ),
                _MeasurementAddButton(onPressed: () => _edit()),
              ],
            ),
    );
  }
}
