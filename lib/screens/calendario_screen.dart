import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/scadenza.dart';
import '../services/category_service.dart';
import '../services/database_helper.dart';
import '../widgets/oneapp_top_header.dart';
import 'modifica_scadenza_screen.dart';
import 'nuova_scadenza_screen.dart';

enum _ModalitaCalendario { lista, calendario, anno }

enum _FiltroStatoReminder { tutte, attive, scadute, eseguite }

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

class _CalendarioScreenState extends State<CalendarioScreen> {
  static const Color _rossoScadutaBordo = Color(0xFFC62828);
  static const Color _rosaScadutaSfondo = Color(0xFFFFEBEE);

  List<Scadenza> _scadenze = [];
  Map<String, String> _categoryIcons = {};
  bool _loading = true;
  _FiltroStatoReminder _filtroStato = _FiltroStatoReminder.tutte;
  bool _mostraEseguite = false;

  _ModalitaCalendario _modalita = _ModalitaCalendario.calendario;
  DateTime _meseCorrente = DateTime(DateTime.now().year, DateTime.now().month, 1);
  int _annoCorrente = DateTime.now().year;
  DateTime _giornoSelezionato = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );

  static const List<String> _giorniSettimana = [
    'Lun',
    'Mar',
    'Mer',
    'Gio',
    'Ven',
    'Sab',
    'Dom',
  ];

  static const List<String> _inizialiSettimana = [
    'L',
    'M',
    'M',
    'G',
    'V',
    'S',
    'D',
  ];

  static const List<String> _mesiIt = [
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

  static const List<String> _giorniSettIt = [
    'Lun',
    'Mar',
    'Mer',
    'Gio',
    'Ven',
    'Sab',
    'Dom',
  ];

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

  List<Scadenza> get _scadenzeOrdinate {
    final copie = _scadenze.where((s) {
      if (s.eseguita) {
        return _filtroStato == _FiltroStatoReminder.eseguite || _mostraEseguite;
      }
      switch (_filtroStato) {
        case _FiltroStatoReminder.tutte:
          return true;
        case _FiltroStatoReminder.attive:
          return s.attiva && !s.isScaduta;
        case _FiltroStatoReminder.scadute:
          return s.attiva && s.isScaduta;
        case _FiltroStatoReminder.eseguite:
          return false;
      }
    }).toList();
    copie.sort((a, b) => a.dataScadenza.compareTo(b.dataScadenza));
    return copie;
  }

  List<Scadenza> _eventiDelGiorno(DateTime giorno) {
    return _scadenzeOrdinate
        .where((s) => _stessoGiorno(s.dataScadenza, giorno))
        .toList();
  }

  List<Scadenza> _eventiDelMese(int anno, int mese) {
    return _scadenzeOrdinate
        .where((s) => s.dataScadenza.year == anno && s.dataScadenza.month == mese)
        .toList();
  }

  Color _coloreEvento(Scadenza s) {
    if (s.eseguita || !s.attiva) return Colors.grey.shade500;
    if (s.isScaduta) return _rossoScadutaBordo;
    return s.isEntrata ? const Color(0xFF0F9D58) : const Color(0xFF1A73E8);
  }

  void _cambiaMese(int deltaMesi) {
    setState(() {
      _meseCorrente = DateTime(_meseCorrente.year, _meseCorrente.month + deltaMesi, 1);
      _annoCorrente = _meseCorrente.year;
      final ultimoGiorno =
          DateTime(_meseCorrente.year, _meseCorrente.month + 1, 0).day;
      final giornoClamp =
          _giornoSelezionato.day > ultimoGiorno ? ultimoGiorno : _giornoSelezionato.day;
      _giornoSelezionato =
          DateTime(_meseCorrente.year, _meseCorrente.month, giornoClamp);
    });
  }

  void _cambiaAnno(int deltaAnni) {
    setState(() {
      _annoCorrente += deltaAnni;
      _meseCorrente = DateTime(_annoCorrente, _meseCorrente.month, 1);
      final ultimoGiorno =
          DateTime(_annoCorrente, _giornoSelezionato.month + 1, 0).day;
      final giornoClamp =
          _giornoSelezionato.day > ultimoGiorno ? ultimoGiorno : _giornoSelezionato.day;
      _giornoSelezionato =
          DateTime(_annoCorrente, _giornoSelezionato.month, giornoClamp);
    });
  }

  Future<void> _apriModifica(Scadenza s) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ModificaScadenzaScreen(scadenza: s),
      ),
    );
    if (updated == true) {
      await _load();
    }
  }

  Future<void> _apriNuovaScadenza() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const NuovaScadenzaScreen(),
      ),
    );
    if (created == true) {
      await _load();
    }
  }

  Future<void> _mostraPopupAttivitaGiorno(DateTime giorno) async {
    final df = DateFormat('dd/MM/yyyy');
    final titoloGiorno = _formatGiornoEsteso(giorno);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final eventi = _eventiDelGiorno(giorno);
        final maxH = MediaQuery.of(ctx).size.height * 0.72;

        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              MediaQuery.of(ctx).viewPadding.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    const Icon(Icons.event_note, color: kAppPrimary, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titoloGiorno,
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          Text(
                            eventi.isEmpty
                                ? 'Nessuna attività programmata'
                                : (eventi.length == 1
                                    ? '1 attività programmata'
                                    : '${eventi.length} attività programmate'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: kAppPrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await _apriNuovaScadenza();
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Nuova'),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Chiudi',
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const Divider(height: 18),
                if (eventi.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      children: [
                        Icon(Icons.event_available, size: 42, color: Colors.grey.shade400),
                        const SizedBox(height: 10),
                        const Text(
                          "Nessuna attività in questo giorno.\nPremi \"Nuova\" per aggiungerne una.",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54, fontSize: 14),
                        ),
                      ],
                    ),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: eventi.length,
                      itemBuilder: (listCtx, i) {
                        final item = eventi[i];
                        return _buildScadenzaCard(
                          item,
                          df,
                          onTapOverride: () async {
                            Navigator.of(ctx).pop();
                            await _apriModifica(item);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _isAssetPath(String path) =>
      path.replaceAll(r'\', '/').trim().startsWith('assets/');

  String _normalizePath(String path) => path.replaceAll(r'\', '/').trim();

  Widget _buildAttivitaIcona(Scadenza s) {
    final scaduta = s.isScaduta && !s.eseguita;
    final fallback = Icon(
      scaduta
          ? Icons.warning_amber_rounded
          : (s.isEntrata ? Icons.arrow_downward : Icons.event),
      color: s.eseguita ? Colors.grey : (scaduta ? _rossoScadutaBordo : kAppPrimary),
      size: 32,
    );

    final path = (s.imagePath != null && s.imagePath!.trim().isNotEmpty)
        ? s.imagePath!.trim()
        : _categoryIcons[s.categoria.trim().toLowerCase()];
    if (path == null || path.trim().isEmpty) {
      return SizedBox(width: 40, height: 40, child: Center(child: fallback));
    }

    Widget img;
    if (_isAssetPath(path)) {
      img = Image.asset(
        _normalizePath(path),
        width: 40,
        height: 40,
        fit: BoxFit.contain,
        cacheWidth: 160,
        errorBuilder: (_, __, ___) => Center(child: fallback),
      );
    } else if (kIsWeb) {
      img = Image.network(
        path,
        width: 40,
        height: 40,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallback),
      );
    } else {
      final f = File(path);
      img = f.existsSync()
          ? Image.file(
              f,
              width: 40,
              height: 40,
              fit: BoxFit.contain,
              cacheWidth: 160,
              errorBuilder: (_, __, ___) => Center(child: fallback),
            )
          : Center(child: fallback);
    }

    return SizedBox(width: 40, height: 40, child: Center(child: img));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: OneAppTopHeader(
        subtitle: 'Calendario',
        onOpenDatabase: widget.onOpenDatabase,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: kAppPrimary))
          : RefreshIndicator(
              onRefresh: _load,
              child: Column(
                children: [
                  _buildSelettoreVista(),
                  _buildStatoFilterBar(
                    scaduteCount: _scadenze.where((s) => !s.eseguita && s.attiva && s.isScaduta).length,
                    eseguiteCount: _scadenze.where((s) => s.eseguita).length,
                  ),
                  Expanded(
                    child: switch (_modalita) {
                      _ModalitaCalendario.lista => _buildVistaLista(),
                      _ModalitaCalendario.calendario => _buildVistaMeseGoogle(),
                      _ModalitaCalendario.anno => _buildVistaAnnoGoogle(),
                    },
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildSelettoreVista() {
    const tabTextStyle = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SegmentedButton<_ModalitaCalendario>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                visualDensity: VisualDensity.compact,
                textStyle: tabTextStyle,
              ),
              segments: const [
                ButtonSegment<_ModalitaCalendario>(
                  value: _ModalitaCalendario.lista,
                  label: Text(
                    'Lista',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: tabTextStyle,
                  ),
                  icon: Icon(Icons.view_agenda_outlined, size: 15),
                ),
                ButtonSegment<_ModalitaCalendario>(
                  value: _ModalitaCalendario.calendario,
                  label: Text(
                    'Calendario',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: tabTextStyle,
                  ),
                  icon: Icon(Icons.calendar_view_month, size: 15),
                ),
                ButtonSegment<_ModalitaCalendario>(
                  value: _ModalitaCalendario.anno,
                  label: Text(
                    'Anno',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: tabTextStyle,
                  ),
                  icon: Icon(Icons.calendar_today, size: 15),
                ),
              ],
              selected: {_modalita},
              onSelectionChanged: (sel) {
                setState(() => _modalita = sel.first);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatoFilterBar({
    required int scaduteCount,
    required int eseguiteCount,
  }) {
    const bluNonScaduta = Color(0xFF1565C0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ChoiceChip(
              label: const Text('Tutte'),
              selected: _filtroStato == _FiltroStatoReminder.tutte && !_mostraEseguite,
              selectedColor: const Color(0xFF37474F),
              labelStyle: TextStyle(
                color: (_filtroStato == _FiltroStatoReminder.tutte && !_mostraEseguite)
                    ? Colors.white
                    : Colors.black87,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (_) => setState(() {
                _filtroStato = _FiltroStatoReminder.tutte;
                _mostraEseguite = false;
              }),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Attive'),
              selected: _filtroStato == _FiltroStatoReminder.attive,
              selectedColor: bluNonScaduta,
              labelStyle: TextStyle(
                color: _filtroStato == _FiltroStatoReminder.attive ? Colors.white : Colors.black87,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (_) => setState(() {
                _filtroStato = _FiltroStatoReminder.attive;
                _mostraEseguite = false;
              }),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text(scaduteCount > 0 ? 'Scadute ($scaduteCount)' : 'Scadute'),
              selected: _filtroStato == _FiltroStatoReminder.scadute,
              selectedColor: _rossoScadutaBordo,
              backgroundColor: scaduteCount > 0 ? _rosaScadutaSfondo : Colors.white,
              side: BorderSide(
                color: scaduteCount > 0 ? _rossoScadutaBordo : Colors.grey.shade300,
              ),
              labelStyle: TextStyle(
                color: _filtroStato == _FiltroStatoReminder.scadute
                    ? Colors.white
                    : (scaduteCount > 0 ? _rossoScadutaBordo : Colors.black87),
                fontWeight: FontWeight.bold,
              ),
              onSelected: (_) => setState(() {
                _filtroStato = _FiltroStatoReminder.scadute;
                _mostraEseguite = false;
              }),
            ),
            const SizedBox(width: 8),
            FilterChip(
              avatar: Icon(
                _mostraEseguite || _filtroStato == _FiltroStatoReminder.eseguite
                    ? Icons.visibility
                    : Icons.visibility_off,
                size: 16,
                color: (_mostraEseguite || _filtroStato == _FiltroStatoReminder.eseguite)
                    ? Colors.white
                    : Colors.black54,
              ),
              label: Text(
                eseguiteCount > 0 ? 'Eseguite ($eseguiteCount)' : 'Eseguite (Nascoste)',
              ),
              selected: _mostraEseguite || _filtroStato == _FiltroStatoReminder.eseguite,
              selectedColor: const Color(0xFF455A64),
              labelStyle: TextStyle(
                color: (_mostraEseguite || _filtroStato == _FiltroStatoReminder.eseguite)
                    ? Colors.white
                    : Colors.black54,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (selected) => setState(() {
                _mostraEseguite = selected;
                if (selected) {
                  _filtroStato = _FiltroStatoReminder.eseguite;
                } else if (_filtroStato == _FiltroStatoReminder.eseguite) {
                  _filtroStato = _FiltroStatoReminder.tutte;
                }
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScadenzaCard(
    Scadenza s,
    DateFormat df, {
    VoidCallback? onTapOverride,
  }) {
    final scaduta = s.isScaduta && !s.eseguita;
    final ritardo = s.giorniRitardo;
    final ritardoTxt = scaduta ? ' • Scaduta $ritardo gg fa' : '';

    return Card(
      color: scaduta ? _rosaScadutaSfondo : Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: scaduta ? _rossoScadutaBordo : Colors.grey.shade300,
          width: scaduta ? 1.6 : 1.0,
        ),
      ),
      child: ListTile(
        onTap: onTapOverride ?? () => _apriModifica(s),
        leading: _buildAttivitaIcona(s),
        title: Text(
          s.titolo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: scaduta ? _rossoScadutaBordo : Colors.black87,
            decoration: s.eseguita ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          '${df.format(s.dataScadenza)} (${s.oraSveglia})$ritardoTxt • ${s.categoria}${s.importo != null ? ' • ${s.importoFormattato}' : ''}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: scaduta ? _rossoScadutaBordo : null,
            fontWeight: scaduta ? FontWeight.w600 : null,
          ),
        ),
        trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.black45),
      ),
    );
  }

  Widget _buildVistaLista() {
    final df = DateFormat('dd/MM/yyyy');
    final lista = _scadenzeOrdinate;

    if (lista.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          Center(child: Text('Nessuna scadenza in calendario')),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: lista.length,
      itemBuilder: (ctx, i) {
        final s = lista[i];
        final mostraDataHeader =
            i == 0 || !_stessoGiorno(lista[i - 1].dataScadenza, s.dataScadenza);
        final isOggi = _stessoGiorno(s.dataScadenza, DateTime.now());
        final scaduta = s.isScaduta && !s.eseguita;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (mostraDataHeader)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 12, bottom: 6),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: scaduta
                            ? _rossoScadutaBordo
                            : (isOggi ? const Color(0xFF1A73E8) : const Color(0xFFE3F2FD)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isOggi ? 'Oggi • ${df.format(s.dataScadenza)}' : df.format(s.dataScadenza),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: (isOggi || scaduta) ? Colors.white : kAppPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            _buildScadenzaCard(s, df),
          ],
        );
      },
    );
  }

  Widget _buildVistaMeseGoogle() {
    final titoloMese = _formatMeseAnno(_meseCorrente);
    final titoloGiorno = _formatGiornoEsteso(_giornoSelezionato);
    final countSelezionato = _eventiDelGiorno(_giornoSelezionato).length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => _cambiaMese(-1),
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Mese precedente',
              ),
              Text(
                titoloMese,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              IconButton(
                onPressed: () => _cambiaMese(1),
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Mese successivo',
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: _giorniSettimana
                .map(
                  (g) => Expanded(
                    child: Center(
                      child: Text(
                        g,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: _buildGrigliaMeseGoogle(),
        ),
        const Divider(height: 1),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          color: const Color(0xFFF8FAFC),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _mostraPopupAttivitaGiorno(_giornoSelezionato),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titoloGiorno,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        countSelezionato == 0
                            ? 'Tocca un giorno per aprire la scheda'
                            : '$countSelezionato ${countSelezionato == 1 ? 'attività' : 'attività'} • Tocca per aprire',
                        style: const TextStyle(fontSize: 11.5, color: kAppPrimary),
                      ),
                    ],
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _apriNuovaScadenza,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Nuova'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGrigliaMeseGoogle() {
    final primoGiorno = DateTime(_meseCorrente.year, _meseCorrente.month, 1);
    final giorniNelMese =
        DateTime(_meseCorrente.year, _meseCorrente.month + 1, 0).day;
    final offsetInizio = primoGiorno.weekday - 1;
    final totaleRighe = (offsetInizio + giorniNelMese + 6) ~/ 7;
    final totaleCelle = totaleRighe * 7;
    final oggi = DateTime.now();

    return LayoutBuilder(
      builder: (context, constraints) {
        const horizontalPad = 6.0;
        const verticalPad = 4.0;
        const spacing = 2.0;

        final availW = constraints.maxWidth - (horizontalPad * 2) - (spacing * 6);
        final availH = constraints.maxHeight - (verticalPad * 2) - (spacing * (totaleRighe - 1));
        final cellW = availW / 7;
        final cellH = (availH > 0 ? availH / totaleRighe : cellW * 1.15);
        final dynamicAspectRatio = (cellW > 0 && cellH > 0) ? (cellW / cellH) : 0.85;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: horizontalPad, vertical: verticalPad),
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totaleCelle,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: spacing,
              crossAxisSpacing: spacing,
              childAspectRatio: dynamicAspectRatio,
            ),
            itemBuilder: (context, index) {
              final numeroGiorno = index - offsetInizio + 1;
              if (numeroGiorno < 1 || numeroGiorno > giorniNelMese) {
                return Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade200, width: 0.6),
                    borderRadius: BorderRadius.circular(6),
                  ),
                );
              }

              final dataCella =
                  DateTime(_meseCorrente.year, _meseCorrente.month, numeroGiorno);
              final selezionata = _stessoGiorno(dataCella, _giornoSelezionato);
              final isOggi = _stessoGiorno(dataCella, oggi);
              final eventiCella = _eventiDelGiorno(dataCella);

              return InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () {
                  setState(() => _giornoSelezionato = dataCella);
                  _mostraPopupAttivitaGiorno(dataCella);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                  decoration: BoxDecoration(
                    color: selezionata
                        ? const Color(0xFF1A73E8).withValues(alpha: 0.12)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: selezionata ? const Color(0xFF1A73E8) : Colors.grey.shade300,
                      width: selezionata ? 1.4 : 0.7,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isOggi ? const Color(0xFF1A73E8) : Colors.transparent,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$numeroGiorno',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight:
                                  (isOggi || selezionata) ? FontWeight.bold : FontWeight.w500,
                              color: isOggi ? Colors.white : Colors.black87,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Expanded(
                        child: ClipRect(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ...eventiCella.take(2).map(
                                (ev) => Container(
                                  margin: const EdgeInsets.only(bottom: 1),
                                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0.5),
                                  decoration: BoxDecoration(
                                    color: _coloreEvento(ev),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Text(
                                    ev.titolo,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 8,
                                      fontWeight: FontWeight.w600,
                                      height: 1.05,
                                    ),
                                  ),
                                ),
                              ),
                              if (eventiCella.length > 2)
                                Text(
                                  '+${eventiCella.length - 2}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1A73E8),
                                    height: 1.0,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildVistaAnnoGoogle() {
    final oggi = DateTime.now();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => _cambiaAnno(-1),
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Anno precedente',
              ),
              Text(
                '$_annoCorrente',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              IconButton(
                onPressed: () => _cambiaAnno(1),
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Anno successivo',
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 20),
            itemCount: 12,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 8,
              childAspectRatio: 0.76,
            ),
            itemBuilder: (context, index) {
              final mese = index + 1;
              final nomeMese = _mesiIt[mese - 1];
              final eventiMese = _eventiDelMese(_annoCorrente, mese);
              final isMeseCorrente =
                  oggi.year == _annoCorrente && oggi.month == mese;

              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  setState(() {
                    _meseCorrente = DateTime(_annoCorrente, mese, 1);
                    _giornoSelezionato = DateTime(_annoCorrente, mese, 1);
                    _modalita = _ModalitaCalendario.calendario;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isMeseCorrente ? const Color(0xFF1A73E8) : Colors.grey.shade300,
                      width: isMeseCorrente ? 1.4 : 0.8,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              nomeMese,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: isMeseCorrente
                                    ? const Color(0xFF1A73E8)
                                    : Colors.black87,
                              ),
                            ),
                          ),
                          if (eventiMese.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE3F2FD),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${eventiMese.length}',
                                style: const TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: kAppPrimary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: _inizialiSettimana
                            .map(
                              (iniz) => Expanded(
                                child: Center(
                                  child: Text(
                                    iniz,
                                    style: const TextStyle(
                                      fontSize: 8,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 2),
                      Expanded(
                        child: _buildMiniGrigliaMese(_annoCorrente, mese, oggi),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMiniGrigliaMese(int anno, int mese, DateTime oggi) {
    final primoGiorno = DateTime(anno, mese, 1);
    final giorniNelMese = DateTime(anno, mese + 1, 0).day;
    final offsetInizio = primoGiorno.weekday - 1;

    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 42,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 1,
        crossAxisSpacing: 1,
      ),
      itemBuilder: (context, idx) {
        final giornoNum = idx - offsetInizio + 1;
        if (giornoNum < 1 || giornoNum > giorniNelMese) {
          return const SizedBox.shrink();
        }

        final dataCella = DateTime(anno, mese, giornoNum);
        final isOggi = _stessoGiorno(dataCella, oggi);
        final eventi = _eventiDelGiorno(dataCella);
        final haEventi = eventi.isNotEmpty;

        Color? bgColore;
        Color testoColore = Colors.black87;

        if (isOggi) {
          bgColore = const Color(0xFF1A73E8);
          testoColore = Colors.white;
        } else if (haEventi) {
          bgColore = _coloreEvento(eventi.first).withValues(alpha: 0.22);
          testoColore = Colors.black87;
        }

        return GestureDetector(
          onTap: () {
            setState(() {
              _meseCorrente = DateTime(anno, mese, 1);
              _giornoSelezionato = dataCella;
              _modalita = _ModalitaCalendario.calendario;
            });
            _mostraPopupAttivitaGiorno(dataCella);
          },
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bgColore,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$giornoNum',
              style: TextStyle(
                fontSize: 8.5,
                fontWeight: (isOggi || haEventi) ? FontWeight.bold : FontWeight.normal,
                color: testoColore,
              ),
            ),
          ),
        );
      },
    );
  }
}
