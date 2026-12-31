import '../../services/assets/asset_image_catalog.dart';
import '../../widgets/attivita/stato_filter_bar.dart';
import '../../models/scadenze_calendar_index.dart';

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/settings/calendar_theme_settings.dart';

import '../../app/app_colors.dart';
import '../../models/scadenza.dart';
import '../../services/categories/category_service.dart';
import '../../services/database/database_helper.dart';
import '../../widgets/common/oneapp_top_header.dart';
import '../modifica_scadenza/modifica_scadenza_screen.dart';
import '../nuova_scadenza/nuova_scadenza_screen.dart';

part 'calendar_day_dialog.dart';
part 'calendar_activity_tile.dart';
part 'calendar_controls.dart';
part 'calendar_month.dart';
part 'calendar_year.dart';

enum _ModalitaCalendario { lista, calendario, anno }

class CalendarioScreen extends StatefulWidget {
  final VoidCallback? onOpenDatabase;
  final ValueNotifier<int>? refreshNotifier;

  const CalendarioScreen({
    super.key,
    this.onOpenDatabase,
    this.refreshNotifier,
  });

  @override
  State<CalendarioScreen> createState() => _CalendarioScreenState();
}

const Color _rossoScadutaBordo = Color(0xFFC62828);

const List<String> _giorniSettimana = [
  'Lun',
  'Mar',
  'Mer',
  'Gio',
  'Ven',
  'Sab',
  'Dom',
];

const List<String> _inizialiSettimana = ['L', 'M', 'M', 'G', 'V', 'S', 'D'];

const List<String> _mesiIt = [
  'Gennaio',
  'Febbraio',
  'Marzo',
  'Aprile',
  'Maggio',
  'Giugno',
  'Luglio',
  'Agosto',
  'Settembre',
  'Ottobre',
  'Novembre',
  'Dicembre',
];

const List<String> _giorniSettIt = [
  'Lun',
  'Mar',
  'Mer',
  'Gio',
  'Ven',
  'Sab',
  'Dom',
];

abstract class _CalendarStateBase extends State<CalendarioScreen> {
  List<Scadenza> _scadenze = [];
  Map<String, String> _categoryIcons = {};
  bool _loading = true;
  bool _dark = false;
  Color get _background =>
      _dark ? const Color(0xFF171819) : const Color(0xFFFFFFFF);
  Color get _panel => _dark ? const Color(0xFF222426) : const Color(0xFFF5F7FA);
  Color get _ink => _dark ? const Color(0xFFF4F4F5) : const Color(0xFF171B22);
  Color get _muted => _dark ? const Color(0xFFACB0B6) : const Color(0xFF657083);
  Color get _line => _dark ? const Color(0xFF36393E) : const Color(0xFFE2E6EB);
  Color get _accent =>
      _dark ? const Color(0xFF85B6FF) : const Color(0xFF1565C0);
  Future<void> _loadTheme() async {
    await CalendarThemeSettings.load();
    if (mounted) setState(() => _dark = CalendarThemeSettings.dark.value);
  }

  Future<void> _toggleTheme() async {
    try {
      await CalendarThemeSettings.setDark(!_dark);
      if (mounted) setState(() => _dark = CalendarThemeSettings.dark.value);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Impossibile salvare il tema.')));
    }
  }

  void _today() {
    final now = DateTime.now();
    setState(() {
      _meseCorrente = DateTime(now.year, now.month, 1);
      _annoCorrente = now.year;
      _giornoSelezionato = DateTime(now.year, now.month, now.day);
      if (_modalita == _ModalitaCalendario.lista)
        _modalita = _ModalitaCalendario.calendario;
    });
  }

  FiltroStatoReminder _filtroStato = FiltroStatoReminder.tutte;
  bool _mostraEseguite = false;

  _ModalitaCalendario _modalita = _ModalitaCalendario.calendario;
  DateTime _meseCorrente = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );
  int _annoCorrente = DateTime.now().year;
  DateTime _giornoSelezionato = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );

  @override
  void initState() {
    super.initState();
    widget.refreshNotifier?.addListener(_onExternalRefresh);
    _load();
    CalendarThemeSettings.dark.addListener(_onThemeChanged);
    _loadTheme();
  }

  void _onThemeChanged() {
    if (mounted) setState(() => _dark = CalendarThemeSettings.dark.value);
  }

  void _onExternalRefresh() {
    if (mounted) _load();
  }

  @override
  void dispose() {
    CalendarThemeSettings.dark.removeListener(_onThemeChanged);
    widget.refreshNotifier?.removeListener(_onExternalRefresh);
    super.dispose();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      DatabaseHelper.instance.getAllScadenze(),
      CategoryService.instance.getAllCategoryIcons(),
    ]);
    if (!mounted) return;
    setState(() {
      _scadenze = results[0] as List<Scadenza>;
      _categoryIcons = results[1] as Map<String, String>;
      _loading = false;
    });
  }

  bool _stessoGiorno(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _formatMeseAnno(DateTime dt) => '${_mesiIt[dt.month - 1]} ${dt.year}';

  String _formatGiornoEsteso(DateTime dt) {
    final nomeGiorno = _giorniSettIt[dt.weekday - 1];
    final nomeMese = _mesiIt[dt.month - 1].toLowerCase();
    return '$nomeGiorno ${dt.day} $nomeMese ${dt.year}';
  }

  Iterable<Scadenza> get _filteredActivities {
    return _scadenze.where((s) {
      if (s.eseguita) {
        return _filtroStato == FiltroStatoReminder.eseguite || _mostraEseguite;
      }
      switch (_filtroStato) {
        case FiltroStatoReminder.tutte:
          return true;
        case FiltroStatoReminder.attive:
          return s.attiva && !s.isScaduta;
        case FiltroStatoReminder.scadute:
          return s.attiva && s.isScaduta;
        case FiltroStatoReminder.eseguite:
        case FiltroStatoReminder.eliminate:
          return false;
      }
    });
  }

  ScadenzeCalendarIndex _calendarIndex = ScadenzeCalendarIndex(const []);

  List<Scadenza> get _scadenzeOrdinate => _calendarIndex.ordered;
  List<Scadenza> _eventiDelGiorno(DateTime giorno) =>
      _calendarIndex.day(giorno);
  List<Scadenza> _eventiDelMese(int anno, int mese) =>
      _calendarIndex.month(anno, mese);

  Color _coloreEvento(Scadenza s) {
    if (s.eseguita || !s.attiva) return Colors.grey.shade500;
    if (s.isScaduta)
      return _dark ? const Color(0xFFFF8989) : _rossoScadutaBordo;
    return s.isEntrata
        ? (_dark ? const Color(0xFF70D59B) : const Color(0xFF0F9D58))
        : _accent;
  }

  void _cambiaMese(int deltaMesi) {
    setState(() {
      _meseCorrente = DateTime(
        _meseCorrente.year,
        _meseCorrente.month + deltaMesi,
        1,
      );
      _annoCorrente = _meseCorrente.year;
      final ultimoGiorno = DateTime(
        _meseCorrente.year,
        _meseCorrente.month + 1,
        0,
      ).day;
      final giornoClamp = _giornoSelezionato.day > ultimoGiorno
          ? ultimoGiorno
          : _giornoSelezionato.day;
      _giornoSelezionato = DateTime(
        _meseCorrente.year,
        _meseCorrente.month,
        giornoClamp,
      );
    });
  }

  void _cambiaAnno(int deltaAnni) {
    setState(() {
      _annoCorrente += deltaAnni;
      _meseCorrente = DateTime(_annoCorrente, _meseCorrente.month, 1);
      final ultimoGiorno = DateTime(
        _annoCorrente,
        _giornoSelezionato.month + 1,
        0,
      ).day;
      final giornoClamp = _giornoSelezionato.day > ultimoGiorno
          ? ultimoGiorno
          : _giornoSelezionato.day;
      _giornoSelezionato = DateTime(
        _annoCorrente,
        _giornoSelezionato.month,
        giornoClamp,
      );
    });
  }

  Future<void> _apriModifica(Scadenza s) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ModificaScadenzaScreen(scadenza: s)),
    );
    if (updated == true) {
      await _load();
    }
  }

  Future<void> _apriNuovaScadenza() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => NuovaScadenzaScreen(initialDate: _giornoSelezionato),
      ),
    );
    if (created == true) {
      await _load();
    }
  }

  bool _isAssetPath(String path) => AssetImageCatalog.isAssetPath(path);
  String _normalizePath(String path) => AssetImageCatalog.normalizePath(path);

  Future<void> _mostraPopupAttivitaGiorno(DateTime giorno);

  Widget _buildAttivitaIcona(Scadenza s);

  Widget _buildScadenzaCard(
    Scadenza s,
    DateFormat df, {
    VoidCallback? onTapOverride,
  });

  Widget _buildVistaLista();

  Widget _buildSelettoreVista();

  Widget _buildStatoFilterBar({
    required int scaduteCount,
    required int eseguiteCount,
  });

  Widget _buildVistaMeseGoogle();

  Widget _buildGrigliaMeseGoogle();

  Widget _buildVistaAnnoGoogle();

  Widget _buildMiniGrigliaMese(int anno, int mese, DateTime oggi);
}

class _CalendarioScreenState extends _CalendarStateBase
    with
        _CalendarDayDialog,
        _CalendarActivityTile,
        _CalendarControls,
        _CalendarMonth,
        _CalendarYear {}
