part of 'calendario_screen.dart';

mixin _CalendarMonth on _CalendarStateBase {
  @override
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

  @override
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
}
