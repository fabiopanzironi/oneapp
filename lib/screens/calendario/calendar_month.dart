part of 'calendario_screen.dart';

mixin _CalendarMonth on _CalendarStateBase {
  @override
  Widget _buildVistaMeseGoogle() {
    final events = _eventiDelGiorno(_giornoSelezionato);
    final df = DateFormat('dd/MM/yyyy');
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _formatMeseAnno(_meseCorrente),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                  letterSpacing: -.6,
                ),
              ),
            ),
            IconButton(
              onPressed: () => _cambiaMese(-1),
              tooltip: 'Mese precedente',
              icon: Icon(Icons.chevron_left, color: _ink),
            ),
            IconButton(
              onPressed: () => _cambiaMese(1),
              tooltip: 'Mese successivo',
              icon: Icon(Icons.chevron_right, color: _ink),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final day in _giorniSettimana)
              Expanded(
                child: Center(
                  child: Text(
                    day,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _muted,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        _buildGrigliaMeseGoogle(),
        Divider(height: 26, color: _line),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatGiornoEsteso(_giornoSelezionato),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  Text(
                    events.isEmpty
                        ? 'Nessuna attività'
                        : '${events.length} attività',
                    style: TextStyle(color: _muted),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: _apriNuovaScadenza,
              icon: Icon(Icons.add, color: _accent),
              label: Text('Nuova', style: TextStyle(color: _accent)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (events.isEmpty)
          Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              'Non ci sono impegni per questo giorno.',
              style: TextStyle(color: _muted),
            ),
          ),
        for (final event in events) _buildScadenzaCard(event, df),
      ],
    );
  }

  @override
  Widget _buildGrigliaMeseGoogle() {
    final first = DateTime(_meseCorrente.year, _meseCorrente.month, 1);
    final count = DateTime(first.year, first.month + 1, 0).day;
    final start = first.weekday - 1;
    final rows = (start + count + 6) ~/ 7;
    final today = DateTime.now();
    return Column(
      children: [
        for (var row = 0; row < rows; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _dayCell(
                      DateTime(
                        first.year,
                        first.month,
                        row * 7 + col - start + 1,
                      ),
                      today,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _dayCell(DateTime day, DateTime today) {
    final currentMonth = day.month == _meseCorrente.month;
    final selected = _stessoGiorno(day, _giornoSelezionato);
    final isToday = _stessoGiorno(day, today);
    final events = _eventiDelGiorno(day);
    final colors = events.map(_coloreEvento).toSet().take(3).toList();
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Semantics(
        button: true,
        selected: selected,
        label: '${_formatGiornoEsteso(day)}, ${events.length} attività',
        child: Material(
          color: selected
              ? (_dark ? const Color(0xFF345A88) : const Color(0xFFDCEBFF))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() {
              _giornoSelezionato = day;
              _meseCorrente = DateTime(day.year, day.month);
              _annoCorrente = day.year;
            }),
            onLongPress: () {
              setState(() {
                _giornoSelezionato = day;
                _meseCorrente = DateTime(day.year, day.month);
                _annoCorrente = day.year;
              });
              _mostraPopupAttivitaGiorno(day);
            },
            child: SizedBox(
              height: 48,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 30,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isToday
                          ? const Color(0xFF1565C0)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${day.day}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: selected || isToday
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isToday
                            ? Colors.white
                            : currentMonth
                                ? _ink
                                : _muted.withValues(alpha: .6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  SizedBox(
                    height: 8,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final color in colors)
                          Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
