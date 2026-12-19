import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/scadenza.dart';

enum ModalitaCalendario { lista, google, anno }

class CalendarioScadenzeView extends StatefulWidget {
  final List<Scadenza> scadenze;
  final void Function(Scadenza scadenza)? onTapScadenza;
  final void Function(Scadenza scadenza, bool eseguita)? onToggleEseguita;
  final void Function(DateTime giornoSelezionato)? onNuovaScadenzaInGiorno;
  final VoidCallback? onTapDatabase;
  final Color Function(String categoria)? coloreCategoria;

  const CalendarioScadenzeView({
    super.key,
    required this.scadenze,
    this.onTapScadenza,
    this.onToggleEseguita,
    this.onNuovaScadenzaInGiorno,
    this.onTapDatabase,
    this.coloreCategoria,
  });

  @override
  State<CalendarioScadenzeView> createState() => _CalendarioScadenzeViewState();
}

class _CalendarioScadenzeViewState extends State<CalendarioScadenzeView> {
  static const Color _rossoScadutaBordo = Color(0xFFC62828);
  static const Color _rosaScadutaSfondo = Color(0xFFFFEBEE);

  ModalitaCalendario _modalita = ModalitaCalendario.google;
  DateTime _meseCorrente = DateTime(DateTime.now().year, DateTime.now().month, 1);
  int _annoCorrente = DateTime.now().year;
  DateTime _giornoSelezionato = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  bool _soloAttive = true;
  bool _nascondiEseguite = true; // Eseguite nascoste per default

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

  bool _stessoGiorno(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<Scadenza> get _scadenzeFiltrate {
    return widget.scadenze.where((s) {
      if (_soloAttive && !s.attiva) return false;
      if (_nascondiEseguite && s.eseguita) return false;
      return true;
    }).toList()
      ..sort((a, b) => a.dataScadenza.compareTo(b.dataScadenza));
  }

  List<Scadenza> _scadenzeDelGiorno(DateTime giorno) {
    return _scadenzeFiltrate
        .where((s) => _stessoGiorno(s.dataScadenza, giorno))
        .toList();
  }

  List<Scadenza> _scadenzeDelMese(int anno, int mese) {
    return _scadenzeFiltrate
        .where((s) => s.dataScadenza.year == anno && s.dataScadenza.month == mese)
        .toList();
  }

  Color _colorePerScadenza(Scadenza s) {
    if (s.isScaduta && !s.eseguita) {
      return _rossoScadutaBordo;
    }
    if (widget.coloreCategoria != null) {
      return widget.coloreCategoria!(s.categoria);
    }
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

  void _vaiAdOggi() {
    final oggi = DateTime.now();
    setState(() {
      _annoCorrente = oggi.year;
      _meseCorrente = DateTime(oggi.year, oggi.month, 1);
      _giornoSelezionato = DateTime(oggi.year, oggi.month, oggi.day);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      children: [
        _buildBarraControlli(theme, colorScheme),
        Expanded(
          child: switch (_modalita) {
            ModalitaCalendario.lista => _buildModalitaLista(theme, colorScheme),
            ModalitaCalendario.google => _buildModalitaGoogle(theme, colorScheme),
            ModalitaCalendario.anno => _buildModalitaAnno(theme, colorScheme),
          },
        ),
      ],
    );
  }

  Widget _buildBarraControlli(ThemeData theme, ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(
          bottom: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton.filledTonal(
                onPressed: widget.onTapDatabase,
                icon: const Icon(Icons.storage_rounded, size: 20),
                tooltip: 'Database SQL',
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SegmentedButton<ModalitaCalendario>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment<ModalitaCalendario>(
                      value: ModalitaCalendario.lista,
                      label: Text('Lista'),
                      icon: Icon(Icons.view_agenda_rounded, size: 17),
                    ),
                    ButtonSegment<ModalitaCalendario>(
                      value: ModalitaCalendario.google,
                      label: Text('Google Cal'),
                      icon: Icon(Icons.calendar_month_rounded, size: 17),
                    ),
                    ButtonSegment<ModalitaCalendario>(
                      value: ModalitaCalendario.anno,
                      label: Text('Anno'),
                      icon: Icon(Icons.calendar_today_rounded, size: 17),
                    ),
                  ],
                  selected: {_modalita},
                  onSelectionChanged: (selection) {
                    setState(() => _modalita = selection.first);
                  },
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                onPressed: _vaiAdOggi,
                icon: const Icon(Icons.today_rounded, size: 20),
                tooltip: 'Vai a oggi',
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              FilterChip(
                label: const Text('Solo attive'),
                selected: _soloAttive,
                onSelected: (v) => setState(() => _soloAttive = v),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('Nascondi eseguite'),
                selected: _nascondiEseguite,
                onSelected: (v) => setState(() => _nascondiEseguite = v),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModalitaGoogle(ThemeData theme, ColorScheme colorScheme) {
    final eventiGiorno = _scadenzeDelGiorno(_giornoSelezionato);
    final titoloMese = DateFormat('MMMM yyyy', 'it_IT').format(_meseCorrente);
    final titoloGiorno = DateFormat('EEEE d MMMM', 'it_IT').format(_giornoSelezionato);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => _cambiaMese(-1),
                icon: const Icon(Icons.chevron_left_rounded),
                tooltip: 'Mese precedente',
              ),
              Text(
                titoloMese[0].toUpperCase() + titoloMese.substring(1),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              IconButton(
                onPressed: () => _cambiaMese(1),
                icon: const Icon(Icons.chevron_right_rounded),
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
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 4),
        _buildGrigliaMeseGoogle(theme, colorScheme),
        const Divider(height: 1),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          color: colorScheme.surfaceContainerLowest,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  titoloGiorno[0].toUpperCase() + titoloGiorno.substring(1),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (widget.onNuovaScadenzaInGiorno != null)
                FilledButton.tonalIcon(
                  onPressed: () => widget.onNuovaScadenzaInGiorno!(_giornoSelezionato),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Aggiungi'),
                ),
            ],
          ),
        ),
        Expanded(
          child: eventiGiorno.isEmpty
              ? Center(
                  child: Text(
                    'Nessuna scadenza in questo giorno',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: eventiGiorno.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _buildCardScadenza(eventiGiorno[index], theme, colorScheme),
                ),
        ),
      ],
    );
  }

  Widget _buildGrigliaMeseGoogle(ThemeData theme, ColorScheme colorScheme) {
    final primoGiorno = DateTime(_meseCorrente.year, _meseCorrente.month, 1);
    final giorniNelMese =
        DateTime(_meseCorrente.year, _meseCorrente.month + 1, 0).day;
    final offsetInizio = primoGiorno.weekday - 1;
    final totaleCelle = ((offsetInizio + giorniNelMese + 6) ~/ 7) * 7;
    final oggi = DateTime.now();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: totaleCelle,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 7,
          mainAxisSpacing: 2,
          crossAxisSpacing: 2,
          childAspectRatio: 0.78,
        ),
        itemBuilder: (context, index) {
          final numeroGiorno = index - offsetInizio + 1;
          if (numeroGiorno < 1 || numeroGiorno > giorniNelMese) {
            return Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.25),
                  width: 0.5,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
            );
          }

          final dataCella =
              DateTime(_meseCorrente.year, _meseCorrente.month, numeroGiorno);
          final selezionata = _stessoGiorno(dataCella, _giornoSelezionato);
          final isOggi = _stessoGiorno(dataCella, oggi);
          final eventiCella = _scadenzeDelGiorno(dataCella);

          return InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => setState(() => _giornoSelezionato = dataCella),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
              decoration: BoxDecoration(
                color: selezionata
                    ? const Color(0xFF1A73E8).withValues(alpha: 0.12)
                    : colorScheme.surface,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: selezionata
                      ? const Color(0xFF1A73E8)
                      : colorScheme.outlineVariant.withValues(alpha: 0.4),
                  width: selezionata ? 1.4 : 0.6,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isOggi ? const Color(0xFF1A73E8) : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$numeroGiorno',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight:
                              (isOggi || selezionata) ? FontWeight.bold : FontWeight.w500,
                          color: isOggi ? Colors.white : colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  ...eventiCella.take(2).map(
                    (ev) => Container(
                      margin: const EdgeInsets.only(bottom: 1.5),
                      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                      decoration: BoxDecoration(
                        color: _colorePerScadenza(ev),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        ev.titolo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w600,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                  if (eventiCella.length > 2)
                    Text(
                      '+${eventiCella.length - 2}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.primary,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildModalitaAnno(ThemeData theme, ColorScheme colorScheme) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => _cambiaAnno(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Text(
                '$_annoCorrente',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              IconButton(
                onPressed: () => _cambiaAnno(1),
                icon: const Icon(Icons.chevron_right_rounded),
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
              final nomeMese =
                  DateFormat('MMMM', 'it_IT').format(DateTime(_annoCorrente, mese, 1));
              final eventiMese = _scadenzeDelMese(_annoCorrente, mese);
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  setState(() {
                    _meseCorrente = DateTime(_annoCorrente, mese, 1);
                    _giornoSelezionato = DateTime(_annoCorrente, mese, 1);
                    _modalita = ModalitaCalendario.google;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nomeMese[0].toUpperCase() + nomeMese.substring(1),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${eventiMese.length} attività',
                        style: theme.textTheme.labelSmall,
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: Row(
                          children: _inizialiSettimana
                              .map((iniz) => Expanded(child: Center(child: Text(iniz, style: const TextStyle(fontSize: 8)))))
                              .toList(),
                        ),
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

  Widget _buildModalitaLista(ThemeData theme, ColorScheme colorScheme) {
    final lista = _scadenzeFiltrate;
    if (lista.isEmpty) {
      return Center(
        child: Text(
          'Nessuna scadenza trovata con i filtri attivi',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: lista.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) =>
          _buildCardScadenza(lista[index], theme, colorScheme, mostraData: true),
    );
  }

  Widget _buildCardScadenza(
    Scadenza s,
    ThemeData theme,
    ColorScheme colorScheme, {
    bool mostraData = false,
  }) {
    final scaduta = s.isScaduta && !s.eseguita;
    final colore = _colorePerScadenza(s);
    final prefissoImporto = s.importo == null
        ? ''
        : '${s.isEntrata ? '+' : '-'}${s.importoFormattato}';
    final dataStr = DateFormat('dd/MM/yyyy', 'it_IT').format(s.dataScadenza);

    return Card(
      color: scaduta ? _rosaScadutaSfondo : Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: scaduta ? _rossoScadutaBordo : colorScheme.outlineVariant,
          width: scaduta ? 1.6 : 1.0,
        ),
      ),
      child: ListTile(
        onTap: widget.onTapScadenza != null ? () => widget.onTapScadenza!(s) : null,
        leading: widget.onToggleEseguita != null
            ? Checkbox(
                value: s.eseguita,
                onChanged: (val) {
                  if (val != null) widget.onToggleEseguita!(s, val);
                },
              )
            : CircleAvatar(
                backgroundColor: colore.withValues(alpha: 0.15),
                child: Icon(
                  scaduta
                      ? Icons.warning_amber_rounded
                      : (s.isEntrata ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded),
                  color: colore,
                  size: 18,
                ),
              ),
        title: Text(
          s.titolo,
          style: theme.textTheme.titleSmall?.copyWith(
            decoration: s.eseguita ? TextDecoration.lineThrough : null,
            fontWeight: FontWeight.w600,
            color: scaduta ? _rossoScadutaBordo : null,
          ),
        ),
        subtitle: Text(
          mostraData
              ? '$dataStr${scaduta ? ' • Scaduta ${s.giorniRitardo} gg fa' : ''} • ${s.categoria}'
              : '${s.categoria} • ${s.oraSveglia} • ${s.periodicita}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scaduta ? _rossoScadutaBordo : null,
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (prefissoImporto.isNotEmpty)
              Text(
                prefissoImporto,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colore,
                ),
              ),
            if (s.allegatoPath != null || s.imagePath != null)
              Icon(
                Icons.attach_file_rounded,
                size: 15,
                color: colorScheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
  }
}
