import 'dart:async';
import '../../services/activities/activity_maps.dart';
import '../../services/assets/asset_image_catalog.dart';
import '../../widgets/attivita/stato_filter_bar.dart';
import '../../widgets/attivita/attivita_basic_fields.dart';

import 'dart:io';

import '../../widgets/attivita/activity_trash_drag.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/app_colors.dart';
import '../../models/scadenza.dart';
import '../../services/notifications/alarm_service.dart';
import '../../services/categories/category_service.dart';
import '../../services/database/database_helper.dart';
import '../../widgets/common/oneapp_top_header.dart';
import '../modifica_scadenza/modifica_scadenza_screen.dart';
import '../nuova_scadenza/nuova_scadenza_screen.dart';
import 'activity_report.dart';
import 'dashboard_category_filter.dart';

part 'dashboard_alarm_dialogs.dart';
part 'dashboard_layout.dart';
part 'dashboard_controls.dart';
part 'dashboard_activity_tile.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback onOpenSync;
  final VoidCallback? onOpenCategories;
  final ValueNotifier<int>? refreshNotifier;
  const DashboardScreen({
    super.key,
    required this.onOpenSync,
    this.onOpenCategories,
    this.refreshNotifier,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

const Color _rossoScadutaBordo = Color(0xFFC62828);

const Color _rossoScadutaTesto = Color(0xFF990A2C);

const Color _rosaScadutaSfondo = Color(0xFFFFEBEE);

const Color _bluNonScaduta = Color(0xFF1565C0);

abstract class _DashboardStateBase extends State<DashboardScreen>
    with WidgetsBindingObserver {
  final TextEditingController _ricercaCtrl = TextEditingController();
  bool _ricercaAperta = false;
  String _testoRicerca = '';

  List<Scadenza> _scadenze = [];
  List<Scadenza> _deletedActivities = [];
  final Set<int> _restoring = {};
  List<String> _categorie = [];
  Map<String, String> _categoryIcons = {};
  Set<String> _filtroCategorie = {};

  FiltroStatoReminder _filtroStato = FiltroStatoReminder.tutte;
  bool _mostraEseguite = false;
  bool _ripetiSveglieScadute = true;
  bool _allertaMultiplaAvvio = true;
  bool _popupAvvioGiaMostrato = false;

  bool _loading = false;
  int _loadGeneration = 0;
  Scadenza? _draggedActivity;
  bool _movingToTrash = false;
  bool _scrolling = false;
  final ScrollController _dashboardScroll = ScrollController();
  final GlobalKey _dashboardListKey = GlobalKey();
  Timer? _dragScrollTimer;
  int _dragScrollDirection = 0;
  void _updateDragScroll(DragUpdateDetails details) {
    final box = _dashboardListKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !_dashboardScroll.hasClients) return;
    final y = box.globalToLocal(details.globalPosition).dy;
    _dragScrollDirection = y < 72
        ? -1
        : y > box.size.height - 72
            ? 1
            : 0;
    if (_dragScrollDirection == 0) {
      _dragScrollTimer?.cancel();
      _dragScrollTimer = null;
      return;
    }
    _dragScrollTimer ??= Timer.periodic(const Duration(milliseconds: 45), (_) {
      if (!_dashboardScroll.hasClients || _draggedActivity == null) return;
      final position = _dashboardScroll.position;
      final offset = (position.pixels + _dragScrollDirection * 12)
          .clamp(position.minScrollExtent, position.maxScrollExtent)
          .toDouble();
      if (offset != position.pixels) _dashboardScroll.jumpTo(offset);
    });
  }

  void _stopDragScroll() {
    _dragScrollTimer?.cancel();
    _dragScrollTimer = null;
    _dragScrollDirection = 0;
  }

  bool _reordering = false;
  DateTime _due(Scadenza s) {
    final parts = s.oraSveglia.split(':');
    return DateTime(
        s.dataScadenza.year,
        s.dataScadenza.month,
        s.dataScadenza.day,
        int.tryParse(parts.first) ?? 9,
        parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0);
  }

  List<Scadenza> _dashboardOrdered(Iterable<Scadenza> items) {
    int chronological(Scadenza a, Scadenza b) {
      if (a.isScaduta != b.isScaduta) return a.isScaduta ? -1 : 1;
      final cmp = _due(a).compareTo(_due(b));
      return cmp != 0 ? cmp : (a.id ?? 0).compareTo(b.id ?? 0);
    }

    final ranked = items.where((s) => s.dashboardOrder != null).toList()
      ..sort((a, b) => a.dashboardOrder! == b.dashboardOrder!
          ? chronological(a, b)
          : a.dashboardOrder!.compareTo(b.dashboardOrder!));
    final fresh = items.where((s) => s.dashboardOrder == null).toList()
      ..sort(chronological);
    for (final s in fresh) {
      final position =
          ranked.indexWhere((other) => chronological(s, other) < 0);
      ranked.insert(position < 0 ? ranked.length : position, s);
    }
    return ranked;
  }

  Future<void> _reorderActivity(
      Scadenza moving, int gap, List<Scadenza> filtered) async {
    if (_reordering || moving.id == null) return;
    final from = filtered.indexWhere((s) => s.id == moving.id);
    if (from < 0 || gap == from || gap == from + 1) return;
    _endTrashDrag();
    setState(() => _reordering = true);
    try {
      final visible = [...filtered]..removeAt(from);
      final position = gap > from ? gap - 1 : gap;
      final before = position > 0 ? visible[position - 1] : null;
      final after = position < visible.length ? visible[position] : null;
      final all = _dashboardOrdered(_scadenze)
        ..removeWhere((s) => s.id == moving.id);
      final index = after != null
          ? all.indexWhere((s) => s.id == after.id)
          : before != null
              ? all.indexWhere((s) => s.id == before.id) + 1
              : all.length;
      all.insert(index < 0 ? all.length : index, moving);
      // Anche se l’utente chiude la proposta data, la posizione viene salvata.
      await DatabaseHelper.instance
          .saveDashboardOrder(all.map((s) => s.id!).toList());
      if (!mounted) return;
      await _loadData();
      if (!mounted) return;
      final original = _due(moving);
      final anchor = before != null
          ? _due(before)
          : after != null
              ? _due(after)
              : original;
      DateTime proposed = DateTime(anchor.year, anchor.month, anchor.day,
          original.hour, original.minute);
      if (before == null && after == null) return;
      final accepted = await showDialog<DateTime>(
          context: context,
          builder: (ctx) => StatefulBuilder(
              builder: (ctx, update) => Dialog(
                    insetPadding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 24),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22)),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 430),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text("Confermare la data",
                                  style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 12),
                              Row(children: [
                                SizedBox(
                                    width: 30,
                                    height: 30,
                                    child: _leadingScadenza(moving)),
                                const SizedBox(width: 8),
                                Expanded(
                                    child: Text(moving.titolo,
                                        style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700)))
                              ]),
                              const SizedBox(height: 14),
                              if (before != null)
                                Text('Dopo: ${before.titolo}',
                                    style: const TextStyle(
                                        fontSize: 13, color: Colors.black54)),
                              const SizedBox(height: 4),
                              if (after != null)
                                Text('Prima: ${after.titolo}',
                                    style: const TextStyle(
                                        fontSize: 13, color: Colors.black54)),
                              const SizedBox(height: 18),
                              OutlinedButton.icon(
                                  icon:
                                      const Icon(Icons.calendar_today_outlined),
                                  label: Text(DateFormat('dd/MM/yyyy')
                                      .format(proposed)),
                                  onPressed: () async {
                                    final selected = await showDatePicker(
                                        context: ctx,
                                        initialDate: proposed,
                                        firstDate: DateTime(1900),
                                        lastDate: DateTime(2100));
                                    if (selected != null && ctx.mounted)
                                      update(() => proposed = DateTime(
                                          selected.year,
                                          selected.month,
                                          selected.day,
                                          original.hour,
                                          original.minute));
                                  }),
                              Text('Orario invariato: ${moving.oraSveglia}',
                                  style:
                                      const TextStyle(color: Colors.black54)),
                              const SizedBox(height: 18),
                              const Text(
                                  'La posizione verrà mantenuta anche senza modificare la scadenza.',
                                  style: TextStyle(
                                      fontSize: 12.5, color: Colors.black54)),
                              const SizedBox(height: 14),
                              SizedBox(
                                  height: 44,
                                  child: FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, proposed),
                                      style: FilledButton.styleFrom(
                                          backgroundColor:
                                              const Color(0xFF1565C0)),
                                      child: const Text('Conferma'))),
                              const SizedBox(height: 6),
                              TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Annulla')),
                            ]),
                      ),
                    ),
                  )));
      if (!mounted || accepted == null) return;
      final updated = moving.copyWith(dataScadenza: accepted, synced: false);
      await DatabaseHelper.instance.saveDashboardOrder(
          all.map((s) => s.id!).toList(),
          rescheduled: updated);
      if (mounted) await _loadData();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Impossibile salvare lo spostamento.')));
    } finally {
      if (mounted) setState(() => _reordering = false);
    }
  }

  Widget _dropGap(int gap, List<Scadenza> visible) {
    if (_draggedActivity == null) return const SizedBox.shrink();
    return DragTarget<Scadenza>(
        onWillAcceptWithDetails: (d) {
          final from = visible.indexWhere((s) => s.id == d.data.id);
          return from >= 0 && gap != from && gap != from + 1 && !_reordering;
        },
        onAcceptWithDetails: (d) => _reorderActivity(d.data, gap, visible),
        builder: (_, candidates, rejected) => AnimatedContainer(
            duration: const Duration(milliseconds: 100),
            height: 20,
            alignment: Alignment.center,
            child: Container(
                height: candidates.isEmpty ? 2 : 5,
                decoration: BoxDecoration(
                    color: candidates.isEmpty
                        ? Colors.blueGrey.shade100
                        : kAppPrimary,
                    borderRadius: BorderRadius.circular(4)))));
  }

  Timer? _trashToastTimer;
  String? _trashToastText;
  VoidCallback? _trashToastAction;
  bool _trashToastSuccess = false;

  void _hideTrashToast() {
    _trashToastTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _trashToastText = null;
      _trashToastAction = null;
    });
  }

  void _showTrashToast(String message,
      {VoidCallback? action, bool success = false}) {
    if (!mounted) return;
    _trashToastTimer?.cancel();
    setState(() {
      _trashToastText = message;
      _trashToastAction = action;
      _trashToastSuccess = success;
    });
    _trashToastTimer = Timer(const Duration(seconds: 3), _hideTrashToast);
  }

  void _showMovedToast(Scadenza activity) {
    _showTrashToast('Attività spostata nel cestino.', action: () {
      _hideTrashToast();
      unawaited(_restoreFromTrash(activity));
    });
  }

  void _startTrashDrag(Scadenza activity) {
    if (mounted) setState(() => _draggedActivity = activity);
  }

  void _endTrashDrag() {
    _stopDragScroll();
    if (mounted && _draggedActivity != null) {
      setState(() => _draggedActivity = null);
    }
  }

  Future<void> _moveToTrash(Scadenza activity) async {
    _endTrashDrag();
    final id = activity.id;
    if (id == null || _movingToTrash) return;
    _movingToTrash = true;
    _loadGeneration++;
    try {
      final moved = await DatabaseHelper.instance.deleteScadenza(id);
      if (moved == 0) {
        if (mounted) await _loadData();
        return;
      }
      if (mounted) {
        setState(() {
          _scadenze.removeWhere((s) => s.id == id);
          _deletedActivities.insert(
            0,
            activity.copyWith(deletedAt: DateTime.now()),
          );
        });
      }
      if (!mounted) return;
      _showMovedToast(activity);
      try {
        await AlarmService.instance.cancelAlarmForScadenza(id);
      } catch (_) {
        // Deletion has already succeeded. The DB sync will reconcile alarms.
      }
      if (mounted) await _loadData();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Impossibile spostare l’attività nel cestino.'),
          ),
        );
      }
    } finally {
      if (mounted)
        setState(() {
          _movingToTrash = false;
          _loading = false;
        });
    }
  }

  Future<void> _restoreFromTrash(Scadenza activity) async {
    final id = activity.id;
    if (id == null || !_restoring.add(id)) return;
    _loadGeneration++;
    if (mounted) setState(() {});
    try {
      final restored = await DatabaseHelper.instance.restoreScadenza(id);
      if (!mounted) return;
      if (restored > 0) {
        final active = activity.copyWith(
          clearDeletedAt: true,
          eseguita: false,
          attiva: true,
          synced: false,
        );
        _ricercaCtrl.clear();
        setState(() {
          _deletedActivities.removeWhere((s) => s.id == id);
          _scadenze.removeWhere((s) => s.id == id);
          _scadenze.add(active);
          _filtroStato = FiltroStatoReminder.tutte;
          _filtroCategorie.clear();
          _mostraEseguite = false;
          _ricercaAperta = false;
          _testoRicerca = '';
        });
        _showTrashToast('Attività ripristinata.', success: true);
      }
      await _loadData();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ripristino non riuscito. Riprova.')),
        );
      }
    } finally {
      _restoring.remove(id);
      if (mounted) setState(() {});
    }
  }

  List<Map<String, dynamic>> _notificationHistory = [];
  Timer? _historyTimer;
  bool _historyBusy = false;
  int get _unread =>
      _notificationHistory.where((e) => e['seen'] != true).length;
  Future<void> _refreshHistory() async {
    if (_historyBusy || !AlarmService.instance.isAndroid) return;
    _historyBusy = true;
    try {
      final rows = await AlarmService.instance.notificationHistory();
      if (mounted && rows.toString() != _notificationHistory.toString())
        setState(() => _notificationHistory = rows);
    } catch (e) {
      debugPrint('Lettura notifiche: $e');
    } finally {
      _historyBusy = false;
    }
  }

  bool _disablingExpiredAlarms = false;
  void _offerDisableExpiredAlarms() {
    if (_disablingExpiredAlarms) return;
    final now = DateTime.now();
    final count = _scadenze.where((s) => s.hasExpiredAlarm(now)).length;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      duration: const Duration(seconds: 6),
      content: Text(count == 0
          ? 'Nessuna sveglia scaduta attiva.'
          : 'Disattivare tutte le sveglie già scadute ($count)?'),
      action: count == 0
          ? null
          : SnackBarAction(
              label: 'Disattiva',
              onPressed: () async {
                if (_disablingExpiredAlarms) return;
                _disablingExpiredAlarms = true;
                try {
                  final changed = await DatabaseHelper.instance
                      .disableExpiredAlarms(DateTime.now());
                  await AlarmService.instance.syncAllAlarmsFromDb();
                  if (!mounted) return;
                  await _loadData();
                  if (mounted)
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(AlarmService
                                    .instance.androidError.value ==
                                null
                            ? '$changed sveglie scadute disattivate. Attività invariate.'
                            : '$changed sveglie disattivate nel database. Verifica gli avvisi Android: aggiornamento non riuscito.'),
                        duration: const Duration(seconds: 3)));
                } catch (e) {
                  if (mounted)
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content:
                            Text('Impossibile disattivare le sveglie: $e')));
                } finally {
                  _disablingExpiredAlarms = false;
                }
              }),
    ));
  }

  Future<void> _openNotificationHistory() async {
    await _refreshHistory();
    if (!mounted) return;
    final snapshot = List<Map<String, dynamic>>.of(_notificationHistory);
    final unread = snapshot
        .where((e) => e['seen'] != true)
        .map((e) => e['key'].toString())
        .toList();
    final selected = await showDialog<List<String>>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('Notifiche e sveglie'),
              content: SizedBox(
                  width: 330,
                  height: snapshot.isEmpty ? 65 : 300,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('${unread.length} avvisi non visti'),
                    const SizedBox(height: 8),
                    if (snapshot.isEmpty)
                      const Text('Nessuna notifica ricevuta.'),
                    if (snapshot.isNotEmpty)
                      Flexible(
                          child: ListView(shrinkWrap: true, children: [
                        for (final row in snapshot)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                                row['seen'] == true
                                    ? Icons.check_circle_outline
                                    : Icons.notifications_active_outlined,
                                color: row['seen'] == true
                                    ? Colors.grey
                                    : kAppPrimary),
                            title: Text(row['title']?.toString() ?? 'Avviso'),
                            subtitle: Text(row['body']?.toString() ?? ''),
                            trailing: row['seen'] == true
                                ? null
                                : IconButton(
                                    tooltip: 'Segna come vista',
                                    icon: const Icon(Icons.visibility_outlined),
                                    onPressed: () => Navigator.pop(
                                        ctx, [row['key'].toString()])),
                          ),
                      ])),
                  ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Chiudi')),
                FilledButton(
                    onPressed: unread.isEmpty
                        ? null
                        : () => Navigator.pop(ctx, unread),
                    child: const Text('Segna tutte come viste'))
              ],
            ));
    if (selected != null) {
      try {
        await AlarmService.instance.markNotificationsSeen(selected);
        await _refreshHistory();
      } catch (e) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('Impossibile aggiornare le notifiche: $e')));
      }
    }
  }

  Map<String, String> _categoryDescriptions = {};

  void _onExternalRefresh() {
    if (!mounted) return;
    _loadData(checkStartupMultiAlarm: false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.refreshNotifier?.addListener(_onExternalRefresh);
    _ricercaCtrl.addListener(() {
      if (!mounted) return;
      setState(() => _testoRicerca = _ricercaCtrl.text);
    });
    _loadData(checkStartupMultiAlarm: true);
    _refreshHistory();
    if (AlarmService.instance.isAndroid)
      _historyTimer =
          Timer.periodic(const Duration(seconds: 3), (_) => _refreshHistory());
  }

  @override
  void dispose() {
    _historyTimer?.cancel();
    _trashToastTimer?.cancel();
    _stopDragScroll();
    _dashboardScroll.dispose();
    _ricercaCtrl.dispose();
    widget.refreshNotifier?.removeListener(_onExternalRefresh);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _loadData(checkStartupMultiAlarm: false);
      _refreshHistory();
    }
  }

  bool _isScaduta(Scadenza s) => s.isScaduta;

  Color _coloreIconaScadenza(Scadenza s) {
    if (_isScaduta(s)) {
      return s.eseguita ? Colors.grey : _rossoScadutaTesto;
    }
    return s.attiva ? _bluNonScaduta : Colors.grey.shade400;
  }

  bool _isAssetPath(String path) => AssetImageCatalog.isAssetPath(path);
  String _normalizePath(String path) => AssetImageCatalog.normalizePath(path);

  Map<String, String> get _categoryFilterOptions => dashboardCategoryOptions([
        ..._categorie,
        ..._scadenze.map((s) => s.categoria),
        ..._deletedActivities.map((s) => s.categoria),
      ]);

  bool _corrispondeCategoria(Scadenza s) =>
      matchesDashboardCategory(s.categoria, _filtroCategorie);

  Future<void> _apriFiltroCategorie() async {
    FocusScope.of(context).unfocus();
    final selected = await showDashboardCategoryFilter(context,
        categories: _categoryFilterOptions, selected: _filtroCategorie);
    if (!mounted || selected == null) return;
    setState(() {
      _filtroCategorie = selected
          .map((key) => dashboardCategoryKey(
              CategoryService.instance.resolveRenamed(key)))
          .where(_categoryFilterOptions.containsKey)
          .toSet();
    });
  }

  bool _corrispondeRicerca(Scadenza s) {
    if (!_ricercaAperta) return true;
    final query = _testoRicerca.trim().toLowerCase();
    if (query.isEmpty) return true;
    final descrizione = s.titolo.toLowerCase();
    final note = (s.note ?? '').toLowerCase();
    return descrizione.contains(query) ||
        note.contains(query) ||
        s.categoria.toLowerCase().contains(query) ||
        (_categoryDescriptions[s.categoria.toLowerCase()] ?? '')
            .toLowerCase()
            .contains(query) ||
        (s.riferimento ?? '').toLowerCase().contains(query);
  }

  void _attivaRicerca() {
    setState(() => _ricercaAperta = true);
  }

  void _chiudiRicerca() {
    _ricercaCtrl.clear();
    setState(() {
      _ricercaAperta = false;
      _testoRicerca = '';
    });
  }

  Future<void> _loadData({bool checkStartupMultiAlarm = false}) async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    setState(() => _loading = true);
    try {
      final categoryService = CategoryService.instance;
      final categoriesFuture = categoryService.getCategories();
      final results = await Future.wait([
        DatabaseHelper.instance
            .getAllScadenze(includeTrash: true)
            .timeout(const Duration(seconds: 4), onTimeout: () => <Scadenza>[]),
        categoriesFuture.timeout(
          const Duration(seconds: 4),
          onTimeout: () => <String>[],
        ),
        AlarmService.instance.getRipetiSveglieScadute(),
        AlarmService.instance.getAllertaMultiplaAvvio(),
        categoriesFuture.then(
          (cats) => categoryService.getAllCategoryIcons(categories: cats),
        ),
      ]);
      if (!mounted || generation != _loadGeneration) return;
      final allActivities = results[0] as List<Scadenza>;
      final scadenze = allActivities.where((s) => !s.nelCestino).toList();
      final deleted = allActivities.where((s) => s.nelCestino).toList()
        ..sort((a, b) => b.deletedAt!.compareTo(a.deletedAt!));
      final cats = results[1] as List<String>;
      final ripetiScadute = results[2] as bool;
      final allertaMultipla = results[3] as bool;
      final catIcons = results[4] as Map<String, String>;
      final descriptions = <String, String>{};
      for (final cat in cats) {
        descriptions[cat.toLowerCase()] =
            await categoryService.getDescription(cat);
      }
      if (!mounted || generation != _loadGeneration) return;

      setState(() {
        _scadenze = scadenze;
        _deletedActivities = deleted;
        _categorie = cats;
        _categoryIcons = catIcons;
        _categoryDescriptions = descriptions;
        _ripetiSveglieScadute = ripetiScadute;
        _allertaMultiplaAvvio = allertaMultipla;
        final available = _categoryFilterOptions.keys.toSet();
        _filtroCategorie = _filtroCategorie
            .map((key) =>
                dashboardCategoryKey(categoryService.resolveRenamed(key)))
            .where(available.contains)
            .toSet();
        _loading = false;
      });

      await AlarmService.instance.syncAllAlarmsFromDb();
      final androidStatus = await AlarmService.instance.androidStatus();
      if (!mounted || generation != _loadGeneration) return;
      final ringing =
          (await AlarmService.instance.pendingAndroidAlarms()).isNotEmpty;
      if (ringing ||
          (AlarmService.instance.isAndroid &&
              (androidStatus['notifications'] != true ||
                  androidStatus['exact'] != true ||
                  androidStatus['fullscreen'] != true ||
                  androidStatus['ordinaryChannel'] == false ||
                  androidStatus['ordinaryVibration'] == false ||
                  androidStatus['alarmChannel'] == false))) return;

      if (checkStartupMultiAlarm &&
          allertaMultipla &&
          !_popupAvvioGiaMostrato &&
          mounted) {
        final gruppiMultipli = AlarmService.instance
            .raggruppaSveglieAttiveOggiPerOrario(
              scadenze,
              ripetiScadute: ripetiScadute,
            )
            .where((g) => g.count > 1)
            .toList();

        if (gruppiMultipli.isNotEmpty) {
          _popupAvvioGiaMostrato = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _mostraToastEDialogSveglieMultiple(gruppiMultipli);
          });
        }
      }
    } catch (_) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _scadenze = [];
        _deletedActivities = [];
        _categorie = [];
        _filtroCategorie.clear();
        _loading = false;
      });
    }
  }

  Future<void> _modificaScadenza(Scadenza s) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ModificaScadenzaScreen(scadenza: s)),
    );
    if (updated == true && mounted) {
      // The edit screen can also move an activity to Trash.
      try {
        final deleted = await DatabaseHelper.instance.getCestino();
        if (mounted && deleted.any((item) => item.id == s.id)) {
          _showMovedToast(s);
        }
      } catch (_) {}
      if (mounted) await _loadData();
    }
  }

  String _testoImportoChiaro(Scadenza s) {
    if (s.importo == null) return '';
    final raw = s.importoFormattato.trim();
    if (raw.isEmpty || raw.toLowerCase().contains('da definire')) {
      return '';
    }
    return raw;
  }

  void _mostraToastEDialogSveglieMultiple(
    List<GruppoSveglieOrario> gruppiMultipli,
  );

  Future<void> _apriDialogDettaglioSveglieMultiple(
    List<GruppoSveglieOrario> gruppi,
  );

  Widget _buildCampoRicercaTop();

  Widget _buildMultiAlarmDashboardBanner(
    List<GruppoSveglieOrario> gruppiMultipli,
  );

  Widget _buildStatoFilterBar({
    required int scaduteCount,
    required int eseguiteCount,
  });

  Widget _summaryCard(
    String title,
    String value,
    Color bg,
    Color accent, {
    int scaduteCount = 0,
    String? extraInfo,
  });

  Widget _leadingScadenza(Scadenza s);

  Widget _scadenzaTile(Scadenza s);
  Widget _deletedActivityTile(Scadenza s);
}

class _DashboardScreenState extends _DashboardStateBase
    with
        _DashboardAlarmDialogs,
        _DashboardLayout,
        _DashboardControls,
        _DashboardActivityTile {}
