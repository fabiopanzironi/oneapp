import 'package:flutter/material.dart';
import '../models/scadenza.dart';
import '../widgets/scadenza_form_dialog.dart';
import '../widgets/categoria_outlook_style.dart';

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
    return widget.scadenze.where((s) =>
        !s.isDeleted &&
        s.dataScadenza.year == giorno.year &&
        s.dataScadenza.month == giorno.month &&
        s.dataScadenza.day == giorno.day).toList();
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
        _buildHeader(),
        _buildGiorniSettimanaHeader(),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: isWide ? 1.15 : 0.92,
              crossAxisSpacing: 4,
              mainAxisSpacing: 4,
            ),
            itemCount: 42,
            itemBuilder: (ctx, index) => _buildCellaGiorno(giorniGriglia[index]),
          ),
        ),
      ],
    );

    final agendaWidget = _buildAgendaGiornoSelezionato();

    if (isWide) {
      return Row(
        children: [
          Expanded(flex: 7, child: calendarioWidget),
          const VerticalDivider(width: 1),
          Expanded(flex: 3, child: agendaWidget),
        ],
      );
    }

    return Column(
      children: [
        Expanded(flex: 6, child: calendarioWidget),
        const Divider(height: 1),
        Expanded(flex: 4, child: agendaWidget),
      ],
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Row(
        children: [
          FilledButton.icon(
            onPressed: () => _apriNuovoSuGiorno(_giornoSelezionato),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Nuova'),
          ),
          const SizedBox(width: 6),
          OutlinedButton(
            onPressed: () {
              final now = DateTime.now();
              setState(() {
                _meseCorrente = DateTime(now.year, now.month, 1);
                _giornoSelezionato = DateTime(now.year, now.month, now.day);
              });
            },
            child: const Text('Oggi'),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Mese precedente',
            onPressed: () => setState(() {
              _meseCorrente = DateTime(_meseCorrente.year, _meseCorrente.month - 1, 1);
            }),
            icon: const Icon(Icons.chevron_left),
          ),
          Text(
            '${_mesi[_meseCorrente.month - 1]} ${_meseCorrente.year}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          IconButton(
            tooltip: 'Mese successivo',
            onPressed: () => setState(() {
              _meseCorrente = DateTime(_meseCorrente.year, _meseCorrente.month + 1, 1);
            }),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  Widget _buildGiorniSettimanaHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: _giorniSettimana
            .map((g) => Expanded(
                  child: Center(
                    child: Text(g, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _buildCellaGiorno(DateTime giorno) {
    final now = DateTime.now();
    final isOggi = giorno.year == now.year && giorno.month == now.month && giorno.day == now.day;
    final isSelezionato = giorno.year == _giornoSelezionato.year &&
        giorno.month == _giornoSelezionato.month &&
        giorno.day == _giornoSelezionato.day;
    final nelMese = giorno.month == _meseCorrente.month;
    final eventi = _eventiDelGiorno(giorno);

    return InkWell(
      onTap: () => setState(() => _giornoSelezionato = giorno),
      onDoubleTap: () => _apriNuovoSuGiorno(giorno),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: isSelezionato
              ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.55)
              : (nelMese ? Colors.white : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelezionato
                ? Theme.of(context).colorScheme.primary
                : (isOggi ? Colors.indigo : Colors.grey.shade300),
            width: isSelezionato || isOggi ? 1.6 : 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: isOggi
                      ? BoxDecoration(color: Colors.indigo, borderRadius: BorderRadius.circular(10))
                      : null,
                  child: Text(
                    '${giorno.day}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isOggi ? FontWeight.bold : FontWeight.w500,
                      color: isOggi ? Colors.white : (nelMese ? Colors.black87 : Colors.grey),
                    ),
                  ),
                ),
                if (eventi.isNotEmpty)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: infoCategoria(eventi.first.categoria).colore,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Expanded(
              child: ListView(
                physics: const NeverScrollableScrollPhysics(),
                children: eventi.take(2).map((ev) {
                  final cat = infoCategoria(ev.categoria);
                  final completata = ev.stato == 'completata';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                    decoration: BoxDecoration(
                      color: completata ? Colors.grey.shade300 : cat.colore.withValues(alpha: 0.16),
                      border: Border(left: BorderSide(color: completata ? Colors.grey : cat.colore, width: 2.5)),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      ev.titolo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        decoration: completata ? TextDecoration.lineThrough : null,
                        color: completata ? Colors.black54 : cat.colore,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            if (eventi.length > 2)
              Text(
                '+${eventi.length - 2}',
                style: const TextStyle(fontSize: 9, color: Colors.black54),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAgendaGiornoSelezionato() {
    final eventi = _eventiDelGiorno(_giornoSelezionato);
    final dataLabel =
        '${_giornoSelezionato.day.toString().padLeft(2, '0')}/${_giornoSelezionato.month.toString().padLeft(2, '0')}/${_giornoSelezionato.year}';

    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Agenda del $dataLabel',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
              FilledButton.tonalIcon(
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
                      final cat = infoCategoria(item.categoria);
                      final completata = item.stato == 'completata';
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
                            '${cat.etichetta} • ${item.direzione == 'entrata' ? '+' : '-'}'
                            '${item.importo != null ? '€${item.importo!.toStringAsFixed(2)}' : 'Importo variabile'}',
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
  }
}
