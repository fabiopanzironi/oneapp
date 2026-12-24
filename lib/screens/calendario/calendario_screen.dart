import '../../services/assets/asset_image_catalog.dart';
import '../../widgets/attivita/stato_filter_bar.dart';
import '../../models/scadenze_calendar_index.dart';

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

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

const Color _rosaScadutaSfondo = Color(0xFFFFEBEE);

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
  }

  void _onExternalRefresh() {
    if (mounted) _load();
  }

  @override
  void dispose() {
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
    if (s.isScaduta) return _rossoScadutaBordo;
    return s.isEntrata ? const Color(0xFF0F9D58) : const Color(0xFF1A73E8);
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
      MaterialPageRoute(builder: (_) => const NuovaScadenzaScreen()),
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
