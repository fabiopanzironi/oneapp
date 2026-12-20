part of 'calendario_screen.dart';

mixin _CalendarYear on _CalendarStateBase {
  @override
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

  @override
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
