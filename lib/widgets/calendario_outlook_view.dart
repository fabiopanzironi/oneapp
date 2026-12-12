import 'package:flutter/material.dart';
import '../models/scadenza.dart';
import '../widgets/scadenza_form_dialog.dart';

class _CatStyle {
  final String etichetta;
  final IconData icona;
  final Color colore;

  const _CatStyle({
    required this.etichetta,
    required this.icona,
    required this.colore,
  });
}

_CatStyle _infoCategoriaLocale(String categoria) {
  final clean = categoria.trim();
  final lower = clean.toLowerCase();
  if (lower.contains('bollett') || lower.contains('uten')) {
    return _CatStyle(
      etichetta: clean.isEmpty ? 'Bollette' : clean,
      icona: Icons.bolt_outlined,
      colore: const Color(0xFFEF6C00),
    );
  }
  if (lower.contains('casa') || lower.contains('affitt') || lower.contains('mutu')) {
    return _CatStyle(
      etichetta: clean.isEmpty ? 'Casa' : clean,
      icona: Icons.home_outlined,
      colore: const Color(0xFF1565C0),
    );
  }
  if (lower.contains('auto') || lower.contains('moto') || lower.contains('assicur')) {
    return _CatStyle(
      etichetta: clean.isEmpty ? 'Auto e Moto' : clean,
      icona: Icons.directions_car_outlined,
      colore: const Color(0xFF2E7D32),
    );
  }
  if (lower.contains('salut') || lower.contains('medic')) {
    return _CatStyle(
      etichetta: clean.isEmpty ? 'Salute' : clean,
      icona: Icons.health_and_safety_outlined,
      colore: const Color(0xFFC62828),
    );
  }
  if (lower.contains('lavor') || lower.contains('fisc')) {
    return _CatStyle(
      etichetta: clean.isEmpty ? 'Lavoro' : clean,
      icona: Icons.work_outline,
      colore: const Color(0xFF6A1B9A),
    );
  }
  return _CatStyle(
    etichetta: clean.isEmpty ? 'Altro' : clean,
    icona: Icons.event_note_outlined,
    colore: const Color(0xFF00838F),
  );
}

class CalendarioOutlookView extends StatefulWidget {
  final List<Scadenza> scadenze;
  final Future<void> Function(Scadenza nuova) onAggiungi;
  final Future<void> Function(Scadenza modificata) onModifica;
  final Future<void> Function(Scadenza eliminata) onElimina;
  final Future<void> Function(Scadenza item) onCompleta;

  const CalendarioOutlookView({
    super.key,
    required this.scadenze,
    required this.onAggiungi,
    required this.onModifica,
    required this.onElimina,
    required this.onCompleta,
  });

  @override
  State<CalendarioOutlookView> createState() => _CalendarioOutlookViewState();
}

class _CalendarioOutlookViewState extends State<CalendarioOutlookView> {
  late DateTime _meseCorrente;
  late DateTime _giornoSelezionato;

  static const _mesi = [
    'Gennaio', 'Febbraio', 'Marzo', 'Aprile', 'Maggio', 'Giugno',
    'Luglio', 'Agosto', 'Settembre', 'Ottobre', 'Novembre', 'Dicembre'
  ];

  static const _giorniSettimana = ['Lun', 'Mar', 'Mer', 'Gio', 'Ven', 'Sab', 'Dom'];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _meseCorrente = DateTime(now.year, now.month, 1);
    _giornoSelezionato = DateTime(now.year, now.month, now.day);
  }

  List<Scadenza> _eventiDelGiorno(DateTime giorno) {
    return widget.scadenze
        .where((s) =>
            !s.isDeleted &&
            s.dataScadenza.year == giorno.year &&
            s.dataScadenza.month == giorno.month &&
            s.dataScadenza.day == giorno.day)
        .toList();
  }

  Future<void> _apriNuovoSuGiorno(DateTime giorno) async {
    final res = await mostraFormScadenza(context, dataIniziale: giorno);
    if (res != null && !res.elimina) {
      await widget.onAggiungi(res.scadenza);
    }
  }

  Future<void> _apriModifica(Scadenza item) async {
    final res = await mostraFormScadenza(context, esistente: item);
    if (res != null) {
      if (res.elimina) {
        await widget.onElimina(res.scadenza);
      } else {
        await widget.onModifica(res.scadenza);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 900;
    final primoDelMese = DateTime(_meseCorrente.year, _meseCorrente.month, 1);
    final offsetInizio = primoDelMese.weekday - 1;
    final inizioGriglia = primoDelMese.subtract(Duration(days: offsetInizio));
    final giorniGriglia = List.generate(42, (i) => inizioGriglia.add(Duration(days: i)));

    final calendarioWidget = Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    _meseCorrente = DateTime(_meseCorrente.year, _meseCorrente.month - 1, 1);
                  });
                },
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  '${_mesi[_meseCorrente.month - 1]} ${_meseCorrente.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    _meseCorrente = DateTime(_meseCorrente.year, _meseCorrente.month + 1, 1);
                  });
                },
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        Row(
          children: _giorniSettimana
              .map((g) => Expanded(
                    child: Center(
                      child: Text(
                        g,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ),
                  ))
              .toList(),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: GridView.builder(
            itemCount: giorniGriglia.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 0.95,
            ),
            itemBuilder: (ctx, idx) {
              final giorno = giorniGriglia[idx];
              final inMese = giorno.month == _meseCorrente.month;
              final selezionato = giorno.year == _giornoSelezionato.year &&
                  giorno.month == _giornoSelezionato.month &&
                  giorno.day == _giornoSelezionato.day;
              final oggi = DateTime.now();
              final isOggi = giorno.year == oggi.year &&
                  giorno.month == oggi.month &&
                  giorno.day == oggi.day;
              final eventi = _eventiDelGiorno(giorno);

              return InkWell(
                onTap: () => setState(() => _giornoSelezionato = giorno),
                child: Container(
                  margin: const EdgeInsets.all(2),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: selezionato
                        ? Theme.of(context).colorScheme.primaryContainer
                        : (isOggi
                            ? Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.45)
                            : null),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: selezionato
                          ? Theme.of(context).colorScheme.primary
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${giorno.day}',
                        style: TextStyle(
                          fontWeight: isOggi || selezionato ? FontWeight.bold : FontWeight.normal,
                          color: inMese ? null : Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (eventi.isNotEmpty)
                        Expanded(
                          child: ListView.builder(
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: eventi.length > 2 ? 2 : eventi.length,
                            itemBuilder: (_, i) {
                              final ev = eventi[i];
                              final cat = _infoCategoriaLocale(ev.categoria);
                              return Container(
                                margin: const EdgeInsets.only(bottom: 2),
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: cat.colore.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  ev.titolo,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: cat.colore,
                                    fontWeight: FontWeight.w600,
                                    decoration: ev.eseguita ? TextDecoration.lineThrough : null,
                                  ),
                                ),
                              );
                            },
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

    final eventi = _eventiDelGiorno(_giornoSelezionato);
    final dataLabel =
        '${_giornoSelezionato.day.toString().padLeft(2, '0')}/${_giornoSelezionato.month.toString().padLeft(2, '0')}/${_giornoSelezionato.year}';

    final pannelloGiorno = Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Dettagli $dataLabel',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _apriNuovoSuGiorno(_giornoSelezionato),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Aggiungi'),
              ),
            ],
          ),
          const Divider(),
          Expanded(
            child: eventi.isEmpty
                ? Center(
                    child: Text(
                      'Nessuna scadenza il $dataLabel.\nPremi "Aggiungi" per inserirne una.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.black54),
                    ),
                  )
                : ListView.separated(
                    itemCount: eventi.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) {
                      final item = eventi[i];
                      final cat = _infoCategoriaLocale(item.categoria);
                      final completata = item.eseguita;
                      return Card(
                        margin: EdgeInsets.zero,
                        child: ListTile(
                          onTap: () => _apriModifica(item),
                          leading: CircleAvatar(
                            backgroundColor: cat.colore.withValues(alpha: 0.15),
                            child: Icon(cat.icona, color: cat.colore, size: 20),
                          ),
                          title: Text(
                            item.titolo,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              decoration: completata ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          subtitle: Text(
                            item.importo != null
                                ? '${cat.etichetta} • ${item.isEntrata ? '+' : '-'}€${item.importo!.toStringAsFixed(2)}'
                                : cat.etichetta,
                          ),
                          trailing: completata
                              ? const Chip(label: Text('Eseguito'))
                              : FilledButton.tonal(
                                  onPressed: () => widget.onCompleta(item),
                                  child: const Text('Eseguito'),
                                ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );

    if (isWide) {
      return Row(
        children: [
          Expanded(flex: 3, child: calendarioWidget),
          const VerticalDivider(width: 1),
          Expanded(flex: 2, child: pannelloGiorno),
        ],
      );
    }

    return Column(
      children: [
        Expanded(flex: 3, child: calendarioWidget),
        const Divider(height: 1),
        Expanded(flex: 2, child: pannelloGiorno),
      ],
    );
  }
}
