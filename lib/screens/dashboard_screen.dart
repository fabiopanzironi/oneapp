import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/scadenza.dart';
import '../services/alarm_service.dart';
import '../services/category_service.dart';
import '../services/database_helper.dart';
import '../services/registration_service.dart';
import '../widgets/account_settings_dialog.dart';
import '../widgets/oneapp_top_header.dart';
import 'modifica_scadenza_screen.dart';
import 'nuova_scadenza_screen.dart';

enum _FiltroStatoReminder { tutte, attive, scadute, eseguite }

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

class _DashboardScreenState extends State<DashboardScreen> with WidgetsBindingObserver {
  static const Color _rossoScadutaBordo = Color(0xFFC62828);
  static const Color _rossoScadutaTesto = Color(0xFF990A2C);
  static const Color _rosaScadutaSfondo = Color(0xFFFFEBEE);
  static const Color _bluNonScaduta = Color(0xFF1565C0);

  final TextEditingController _ricercaCtrl = TextEditingController();
  bool _ricercaAperta = false;
  String _testoRicerca = '';

  List<Scadenza> _scadenze = [];
  List<String> _categorie = [];
  Map<String, String> _categoryIcons = {};
  String _filtroCategoria = 'Tutte';

  _FiltroStatoReminder _filtroStato = _FiltroStatoReminder.tutte;
  bool _mostraEseguite = false;
  bool _ripetiSveglieScadute = true;
  bool _allertaMultiplaAvvio = true;
  bool _popupAvvioGiaMostrato = false;

  bool _loading = false;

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

  bool _isAssetPath(String path) {
    final normalized = path.replaceAll(r'\', '/').trim();
    return normalized.startsWith('assets/');
  }

  String _normalizePath(String path) => path.replaceAll(r'\', '/').trim();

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
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        DatabaseHelper.instance
            .getAllScadenze()
            .timeout(const Duration(seconds: 4), onTimeout: () => <Scadenza>[]),
        CategoryService.instance
            .getCategories()
            .timeout(const Duration(seconds: 4), onTimeout: () => <String>[]),
        AlarmService.instance.getRipetiSveglieScadute(),
        AlarmService.instance.getAllertaMultiplaAvvio(),
        CategoryService.instance.getAllCategoryIcons(),
      ]);
      if (!mounted) return;
      final scadenze = results[0] as List<Scadenza>;
      final cats = results[1] as List<String>;
      final ripetiScadute = results[2] as bool;
      final allertaMultipla = results[3] as bool;
      final catIcons = results[4] as Map<String, String>;

      setState(() {
        _scadenze = scadenze;
        _categorie = cats;
        _categoryIcons = catIcons;
        _ripetiSveglieScadute = ripetiScadute;
        _allertaMultiplaAvvio = allertaMultipla;
        if (_filtroCategoria != 'Tutte' && !_categorie.contains(_filtroCategoria)) {
          _filtroCategoria = 'Tutte';
        }
        _loading = false;
      });

      await AlarmService.instance.syncAllAlarmsFromDb();

      if (checkStartupMultiAlarm && allertaMultipla && !_popupAvvioGiaMostrato && mounted) {
        final gruppiMultipli = AlarmService.instance
            .raggruppaSveglieAttiveOggiPerOrario(scadenze, ripetiScadute: ripetiScadute)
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
      if (!mounted) return;
      setState(() {
        _scadenze = [];
        _categorie = [];
        _filtroCategoria = 'Tutte';
        _loading = false;
      });
    }
  }

  Future<void> _apriDialogImpostazioniAvvisi() async {
    bool ripetiScaduteTmp = _ripetiSveglieScadute;
    bool allertaMultiplaTmp = _allertaMultiplaAvvio;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text(
            'Impostazioni sveglie e avvisi',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ripeti sveglie scadute'),
                subtitle: const Text('Riavvisa ogni giorno all\'orario previsto per le attività scadute'),
                value: ripetiScaduteTmp,
                onChanged: (v) => setModalState(() => ripetiScaduteTmp = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Allerta sveglie multiple all\'avvio'),
                subtitle: const Text('Mostra un avviso se ci sono più sveglie allo stesso orario oggi'),
                value: allertaMultiplaTmp,
                onChanged: (v) => setModalState(() => allertaMultiplaTmp = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () async {
                await AlarmService.instance.setRipetiSveglieScadute(ripetiScaduteTmp);
                await AlarmService.instance.setAllertaMultiplaAvvio(allertaMultiplaTmp);
                if (!mounted) return;
                setState(() {
                  _ripetiSveglieScadute = ripetiScaduteTmp;
                  _allertaMultiplaAvvio = allertaMultiplaTmp;
                });
                if (ctx.mounted) Navigator.of(ctx).pop();
                await _loadData(checkStartupMultiAlarm: false);
              },
              child: const Text('Salva'),
            ),
          ],
        ),
      ),
    );
  }

  void _mostraToastEDialogSveglieMultiple(List<GruppoSveglieOrario> gruppiMultipli) {
    final primoGruppo = gruppiMultipli.first;
    final titoli = primoGruppo.scadenze.map((s) => s.titolo).join(' • ');

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.white,
          elevation: 8,
          duration: const Duration(seconds: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: _rossoScadutaBordo, width: 1.5),
          ),
          content: Row(
            children: [
              const Icon(Icons.notifications_active, color: _rossoScadutaBordo, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${primoGruppo.count} sveglie per oggi alle ${primoGruppo.ora}',
                      style: const TextStyle(
                        color: _rossoScadutaBordo,
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                    Text(
                      titoli,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.black87, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          action: SnackBarAction(
            label: 'Dettagli',
            textColor: _rossoScadutaBordo,
            onPressed: () => _apriDialogDettaglioSveglieMultiple(gruppiMultipli),
          ),
        ),
      );

    _apriDialogDettaglioSveglieMultiple(gruppiMultipli);
  }

  Future<void> _apriDialogDettaglioSveglieMultiple(List<GruppoSveglieOrario> gruppi) async {
    final primo = gruppi.first;
    final tuttiItems = gruppi.expand((g) => g.scadenze).toList();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: _rosaScadutaSfondo,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.notifications_active, color: _rossoScadutaBordo, size: 32),
            ),
            const SizedBox(height: 10),
            Text(
              gruppi.length == 1
                  ? '${primo.count} sveglie per oggi alle ${primo.ora}'
                  : '${tuttiItems.length} sveglie attive oggi',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _rossoScadutaBordo,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Attività con sveglia programmata o scaduta da evadere:',
                style: TextStyle(fontSize: 13, color: Colors.black87),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 250),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: tuttiItems.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final s = tuttiItems[idx];
                    final scaduta = s.isScaduta;
                    final ritardo = s.giorniRitardo;
                    final sottotitolo = scaduta
                        ? 'Scaduta da $ritardo ${ritardo == 1 ? 'giorno' : 'giorni'} • Sveglia ore ${s.oraSveglia}'
                        : 'Scade oggi • Sveglia ore ${s.oraSveglia}';

                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _modificaScadenza(s);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: scaduta ? _rosaScadutaSfondo : const Color(0xFFE3F2FD),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: scaduta ? _rossoScadutaBordo : _bluNonScaduta,
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              scaduta ? Icons.warning_amber_rounded : Icons.alarm,
                              color: scaduta ? _rossoScadutaBordo : _bluNonScaduta,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.titolo,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    sottotitolo,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scaduta ? _rossoScadutaTesto : Colors.black87,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, size: 18, color: Colors.black54),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Chiudi'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _bluNonScaduta),
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() {
                _filtroStato = _FiltroStatoReminder.scadute;
                _mostraEseguite = false;
              });
            },
            child: const Text('Vai alle scadute'),
          ),
        ],
      ),
    );
  }

  Future<void> _modificaScadenza(Scadenza s) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ModificaScadenzaScreen(scadenza: s)),
    );
    if (updated == true) {
      await _loadData();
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

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final oggi = DateTime(now.year, now.month, now.day);

    final aperteAttive = _scadenze.where((s) => !s.eseguita && s.attiva).toList();
    final scaduteList = aperteAttive.where((s) => s.isScaduta).toList();
    final eseguiteList = _scadenze.where((s) => s.eseguita).toList();

    final inAllerta = aperteAttive.where((s) {
      final d = DateTime(s.dataScadenza.year, s.dataScadenza.month, s.dataScadenza.day);
      return d.difference(oggi).inDays <= 7;
    }).length;

    final gruppiSveglieOggi = AlarmService.instance.raggruppaSveglieAttiveOggiPerOrario(
      _scadenze,
      ripetiScadute: _ripetiSveglieScadute,
    );
    final gruppiMultipli = gruppiSveglieOggi.where((g) => g.count > 1).toList();

    final filtrate = _scadenze.where((s) {
      if (_filtroCategoria != 'Tutte' && s.categoria != _filtroCategoria) {
        return false;
      }
      if (!_corrispondeRicerca(s)) {
        return false;
      }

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
    }).toList()
      ..sort((a, b) {
        if (a.isScaduta != b.isScaduta) {
          return a.isScaduta ? -1 : 1;
        }
        return a.dataScadenza.compareTo(b.dataScadenza);
      });

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: OneAppTopHeader(
        enableCardToggle: true,
        actions: [
          IconButton(
            icon: Icon(_ricercaAperta ? Icons.search_off : Icons.search),
            tooltip: 'Cerca attività',
            onPressed: _ricercaAperta ? _chiudiRicerca : _attivaRicerca,
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: Icon(
                  scaduteList.isNotEmpty
                      ? Icons.notifications_active
                      : Icons.notifications_outlined,
                ),
                tooltip: 'Alert e sveglie attive',
                onPressed: () {
                  if (gruppiSveglieOggi.isNotEmpty) {
                    _apriDialogDettaglioSveglieMultiple(gruppiSveglieOggi);
                  } else {
                    setState(() {
                      _filtroStato = _FiltroStatoReminder.scadute;
                      _mostraEseguite = false;
                    });
                  }
                },
              ),
              if (scaduteList.isNotEmpty)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: _rossoScadutaBordo,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${scaduteList.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Impostazioni',
            onSelected: (value) async {
              if (value == 'database') {
                widget.onOpenSync();
              } else if (value == 'impostazioni_avvisi') {
                await _apriDialogImpostazioniAvvisi();
              } else if (value == 'account') {
                final updated = await showAccountSettingsDialog(context);
                if (!mounted || !context.mounted) return;
                if (updated) {
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Account aggiornato.')),
                  );
                }
              } else if (value == 'registrazione') {
                widget.onOpenRegistration();
              }
            },
            itemBuilder: (_) {
              final registrato = RegistrationService.instance.isRegistered;
              return [
                const PopupMenuItem<String>(
                  value: 'database',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.storage, color: kAppPrimary),
                    title: Text('Database'),
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'impostazioni_avvisi',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.alarm, color: kAppPrimary),
                    title: Text('Impostazioni sveglie'),
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'account',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.manage_accounts,
                      color: kAppPrimary,
                    ),
                    title: Text(
                      registrato
                          ? 'Account (attivo)'
                          : 'Account / Registrati',
                    ),
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadData(checkStartupMultiAlarm: false),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_ricercaAperta) ...[
              _buildCampoRicercaTop(),
              const SizedBox(height: 12),
            ],
            if (gruppiMultipli.isNotEmpty) ...[
              _buildMultiAlarmDashboardBanner(gruppiMultipli),
              const SizedBox(height: 12),
            ],
            _summaryCard(
              'In allerta (entro 7 giorni)',
              '$inAllerta',
              const Color(0xFFE3F2FD),
              kAppPrimary,
              scaduteCount: scaduteList.length,
              extraInfo: _loading
                  ? 'Caricamento...'
                  : 'Categorie: ${_categorie.length} • Attive: ${aperteAttive.length} • Eseguite nascoste: ${eseguiteList.length}',
            ),
            const SizedBox(height: 12),
            _buildStatoFilterBar(
              scaduteCount: scaduteList.length,
              eseguiteCount: eseguiteList.length,
            ),
            const SizedBox(height: 14),
            if (filtrate.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.inbox_outlined, size: 48, color: kAppPrimary),
                    const SizedBox(height: 12),
                    const Text(
                      'Nessuna attività visibile con i filtri attuali',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: kAppPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _ricercaAperta && _testoRicerca.trim().isNotEmpty
                          ? 'Nessun risultato per "${_testoRicerca.trim()}" tra descrizione e note.'
                          : (eseguiteList.isNotEmpty && !_mostraEseguite
                              ? 'Le attività eseguite (${eseguiteList.length}) sono nascoste di default. Usa il filtro "Eseguite" per vederle.'
                              : 'Tocca "Nuova Scadenza" in basso per inserire un promemoria.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              )
            else
              ...filtrate.map((s) => _scadenzaTile(s)),
            const SizedBox(height: 80),
          ],
        ),
      ),
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewPadding.bottom + 8),
        child: FloatingActionButton.extended(
          onPressed: () async {
            final created = await Navigator.of(context).push<bool>(
              MaterialPageRoute(builder: (_) => const NuovaScadenzaScreen()),
            );
            if (created == true) {
              await _loadData();
            }
          },
          icon: const Icon(Icons.add),
          label: const Text(
            'Nuova Scadenza',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _buildCampoRicercaTop() {
    return TextField(
      controller: _ricercaCtrl,
      autofocus: true,
      decoration: InputDecoration(
        hintText: 'Cerca in descrizione o note...',
        prefixIcon: const Icon(Icons.search, color: kAppPrimary),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_testoRicerca.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.clear),
                tooltip: 'Cancella testo',
                onPressed: () => _ricercaCtrl.clear(),
              ),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'Chiudi ricerca',
              onPressed: _chiudiRicerca,
            ),
          ],
        ),
        filled: true,
        fillColor: Colors.grey.shade50,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: kAppPrimary, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildMultiAlarmDashboardBanner(List<GruppoSveglieOrario> gruppiMultipli) {
    final primo = gruppiMultipli.first;
    final titoli = primo.scadenze.map((s) => s.titolo).join(' • ');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _rosaScadutaSfondo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _rossoScadutaBordo, width: 1.6),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.notifications_active, color: _rossoScadutaBordo, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Allerta: ${primo.count} sveglie alle ${primo.ora}',
                  style: const TextStyle(
                    color: _rossoScadutaTesto,
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  titoli,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _rossoScadutaBordo,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            onPressed: () => _apriDialogDettaglioSveglieMultiple(gruppiMultipli),
            child: const Text('Gestisci', style: TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatoFilterBar({
    required int scaduteCount,
    required int eseguiteCount,
  }) {
    return SingleChildScrollView(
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
            selectedColor: _bluNonScaduta,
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
                  : (scaduteCount > 0 ? _rossoScadutaTesto : Colors.black87),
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
    );
  }

  Widget _summaryCard(
    String title,
    String value,
    Color bg,
    Color accent, {
    int scaduteCount = 0,
    String? extraInfo,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(color: accent, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              if (scaduteCount > 0)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() {
                    _filtroStato = _FiltroStatoReminder.scadute;
                    _mostraEseguite = false;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _rossoScadutaBordo,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$scaduteCount ${scaduteCount == 1 ? 'Scaduta !' : 'Scadute !'}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(color: accent, fontSize: 24, fontWeight: FontWeight.bold)),
          if (extraInfo != null) ...[
            const SizedBox(height: 6),
            Text(
              extraInfo,
              style: TextStyle(color: accent.withValues(alpha: 0.85), fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ],
        ],
      ),
    );
  }

  Widget _leadingScadenza(Scadenza s) {
    final tint = _coloreIconaScadenza(s);
    final scaduta = _isScaduta(s) && !s.eseguita;

    final fallbackIcon = Icon(
      scaduta
          ? Icons.warning_amber_rounded
          : (((s.svegliaAttiva || s.svegliaAnticipoAttiva) && s.attiva)
              ? Icons.alarm
              : (s.isEntrata ? Icons.arrow_downward : Icons.credit_card)),
      color: tint,
      size: 34,
    );

    final path = (s.imagePath != null && s.imagePath!.trim().isNotEmpty)
        ? s.imagePath!.trim()
        : _categoryIcons[s.categoria.trim().toLowerCase()];
    if (path == null || path.trim().isEmpty) {
      return SizedBox(width: 44, height: 44, child: Center(child: fallbackIcon));
    }

    final isAsset = _isAssetPath(path);
    Widget imgWidget;
    if (isAsset) {
      imgWidget = Image.asset(
        _normalizePath(path),
        width: 44,
        height: 44,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallbackIcon),
      );
    } else if (kIsWeb) {
      imgWidget = Image.network(
        path,
        width: 44,
        height: 44,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallbackIcon),
      );
    } else {
      imgWidget = Image.file(
        File(path),
        width: 44,
        height: 44,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallbackIcon),
      );
    }

    return SizedBox(width: 44, height: 44, child: Center(child: imgWidget));
  }

  Widget _scadenzaTile(Scadenza s) {
    final df = DateFormat('dd/MM/yyyy');
    final scaduta = _isScaduta(s) && !s.eseguita;
    final ritardo = s.giorniRitardo;
    final statoTag = !s.attiva ? ' • Disattivata' : '';
    final importoTesto = _testoImportoChiaro(s);

    final ritardoLabel = scaduta
        ? ' • Scaduta ${ritardo == 1 ? '1 giorno fa' : '$ritardo giorni fa'}'
        : '';

    final importoSegmento = importoTesto.isNotEmpty ? ' • $importoTesto' : '';
    final infoEstesa =
        '${s.categoria} • Scade ${df.format(s.dataScadenza)}$ritardoLabel$importoSegmento$statoTag';

    return Card(
      color: scaduta ? _rosaScadutaSfondo : Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: scaduta ? _rossoScadutaBordo : Colors.grey.shade300,
          width: scaduta ? 1.8 : 1.0,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _modificaScadenza(s),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _leadingScadenza(s),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.titolo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w700,
                              color: scaduta ? _rossoScadutaTesto : Colors.black87,
                              decoration: (s.eseguita || !s.attiva)
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        if (scaduta) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: _rossoScadutaBordo,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Scaduta',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      infoEstesa,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scaduta ? _rossoScadutaTesto : Colors.grey.shade700,
                        fontWeight: scaduta ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                    if (scaduta && s.svegliaAttiva && s.attiva) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.alarm_on, size: 14, color: _rossoScadutaBordo),
                          const SizedBox(width: 4),
                          Text(
                            _ripetiSveglieScadute
                                ? 'Allarme giornaliero attivo ore ${s.oraSveglia}'
                                : 'Sveglia impostata ore ${s.oraSveglia}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: _rossoScadutaBordo,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
