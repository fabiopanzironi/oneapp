import 'dart:async';
import '../../services/settings/advance_notification_settings.dart';
import '../../models/attivita_form_options.dart';
import '../../services/activities/activity_maps.dart';
import '../../services/assets/asset_image_catalog.dart';
import '../../services/voice/voice_input_settings.dart';
import '../../widgets/attivita/stato_filter_bar.dart';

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
import '../../services/registration/registration_service.dart';
import '../../widgets/account/account_settings_dialog.dart';
import '../../widgets/common/oneapp_top_header.dart';
import '../modifica_scadenza/modifica_scadenza_screen.dart';
import '../nuova_scadenza/nuova_scadenza_screen.dart';

part 'dashboard_alarm_dialogs.dart';
part 'dashboard_layout.dart';
part 'dashboard_controls.dart';
part 'dashboard_activity_tile.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback onOpenSync;
  final VoidCallback onOpenRegistration;
  final ValueNotifier<int>? refreshNotifier;
  const DashboardScreen({
    super.key,
    required this.onOpenSync,
    required this.onOpenRegistration,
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
  String _filtroCategoria = 'Tutte';

  FiltroStatoReminder _filtroStato = FiltroStatoReminder.tutte;
  bool _mostraEseguite = false;
  bool _ripetiSveglieScadute = true;
  bool _allertaMultiplaAvvio = true;
  bool _popupAvvioGiaMostrato = false;

  bool _loading = false;
  int _loadGeneration = 0;
  Scadenza? _draggedActivity;
  bool _movingToTrash = false;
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

  void _showTrashToast(String message, {VoidCallback? action, bool success = false}) {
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
          clearDeletedAt: true, eseguita: false, attiva: true, synced: false,
        );
        _ricercaCtrl.clear();
        setState(() {
          _deletedActivities.removeWhere((s) => s.id == id);
          _scadenze.removeWhere((s) => s.id == id);
          _scadenze.add(active);
          _filtroStato = FiltroStatoReminder.tutte;
          _filtroCategoria = 'Tutte';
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

  Map<String, bool> _androidAlertStatus = {};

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
  }

  @override
  void dispose() {
    _trashToastTimer?.cancel();
    _ricercaCtrl.dispose();
    widget.refreshNotifier?.removeListener(_onExternalRefresh);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _popupAvvioGiaMostrato = false;
      _loadData(checkStartupMultiAlarm: true);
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

  bool _corrispondeRicerca(Scadenza s) {
    if (!_ricercaAperta) return true;
    final query = _testoRicerca.trim().toLowerCase();
    if (query.isEmpty) return true;
    final descrizione = s.titolo.toLowerCase();
    final note = (s.note ?? '').toLowerCase();
    return descrizione.contains(query) || note.contains(query);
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

      setState(() {
        _scadenze = scadenze;
        _deletedActivities = deleted;
        _categorie = cats;
        _categoryIcons = catIcons;
        _ripetiSveglieScadute = ripetiScadute;
        _allertaMultiplaAvvio = allertaMultipla;
        if (_filtroCategoria != 'Tutte' &&
            !_categorie.contains(_filtroCategoria)) {
          _filtroCategoria = 'Tutte';
        }
        _loading = false;
      });

      await AlarmService.instance.syncAllAlarmsFromDb();
      final androidStatus = await AlarmService.instance.androidStatus();
      if (!mounted || generation != _loadGeneration) return;
      setState(() => _androidAlertStatus = androidStatus);
      final ringing =
          (await AlarmService.instance.pendingAndroidAlarms()).isNotEmpty;
      if (ringing ||
          (AlarmService.instance.isAndroid &&
              (androidStatus['notifications'] != true ||
                  androidStatus['exact'] != true ||
                  androidStatus['fullscreen'] != true ||
                  androidStatus['ordinaryChannel'] == false ||
                  androidStatus['ordinaryVibration'] == false ||
                  androidStatus['alarmChannel'] == false)))
        return;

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
        _filtroCategoria = 'Tutte';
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

  Future<void> _apriDialogImpostazioniAvvisi();
  Future<void> _apriImpostazioni();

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
