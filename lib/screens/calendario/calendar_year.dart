part of 'calendario_screen.dart';

mixin _CalendarYear on _CalendarStateBase {
  @override
  Widget _buildVistaAnnoGoogle() {
    final today = DateTime.now();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '$_annoCorrente',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
            ),
            IconButton(
              onPressed: () => _cambiaAnno(-1),
              tooltip: 'Anno precedente',
              icon: Icon(Icons.chevron_left, color: _ink),
            ),
            IconButton(
              onPressed: () => _cambiaAnno(1),
              tooltip: 'Anno successivo',
              icon: Icon(Icons.chevron_right, color: _ink),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (_, constraints) {
            final columns = constraints.maxWidth >= 540 ? 3 : 2;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                childAspectRatio: 1.03,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
              ),
              itemCount: 12,
              itemBuilder: (_, i) {
                final month = i + 1;
                final current =
                    today.year == _annoCorrente && today.month == month;
                final events = _eventiDelMese(_annoCorrente, month);
                return Material(
                  color: _panel,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: current ? _accent : _line),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() {
                      _meseCorrente = DateTime(_annoCorrente, month);
                      _giornoSelezionato = DateTime(_annoCorrente, month, 1);
                      _modalita = _ModalitaCalendario.calendario;
                    }),
                    child: Padding(
                      padding: const EdgeInsets.all(9),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _mesiIt[i],
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: current ? _accent : _ink,
                                    fontSize: 13,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (events.isNotEmpty)
                                Text(
                                  '${events.length}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: _accent,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              for (final day in _inizialiSettimana)
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      day,
                                      style: TextStyle(
                                        color: _muted,
                                        fontSize: 9,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Expanded(
                            child: _buildMiniGrigliaMese(
                              _annoCorrente,
                              month,
                              today,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  @override
  Widget _buildMiniGrigliaMese(int anno, int mese, DateTime oggi) {
    final first = DateTime(anno, mese);
    final count = DateTime(anno, mese + 1, 0).day;
    final start = first.weekday - 1;
    return Column(
      children: [
        for (var row = 0; row < 6; row++)
          Expanded(
            child: Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _miniDay(
                      row * 7 + col - start + 1,
                      count,
                      anno,
                      mese,
                      oggi,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _miniDay(int n, int count, int year, int month, DateTime today) {
    if (n < 1 || n > count) return const SizedBox.shrink();
    final day = DateTime(year, month, n);
    final events = _eventiDelGiorno(day);
    final isToday = _stessoGiorno(day, today);
    return Center(
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isToday
              ? const Color(0xFF1565C0)
              : events.isEmpty
                  ? Colors.transparent
                  : _coloreEvento(events.first).withValues(alpha: .23),
          shape: BoxShape.circle,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$n',
            style: TextStyle(
              fontSize: 10,
              color: isToday ? Colors.white : _ink,
              fontWeight: events.isNotEmpty || isToday
                  ? FontWeight.w700
                  : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }
}
