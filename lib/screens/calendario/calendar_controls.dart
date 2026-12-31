part of 'calendario_screen.dart';

mixin _CalendarControls on _CalendarStateBase {
  @override
  Widget build(BuildContext context) {
    _calendarIndex = ScadenzeCalendarIndex(_filteredActivities);
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF1565C0),
      brightness: _dark ? Brightness.dark : Brightness.light,
      surface: _background,
    );
    return Theme(
      data: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: _background,
      ),
      child: Scaffold(
        backgroundColor: _background,
        appBar: OneAppTopHeader(
          titleText: 'Calendario',
          onOpenDatabase: widget.onOpenDatabase,
          actions: [
            IconButton(
              tooltip: _dark ? 'Tema chiaro' : 'Tema scuro',
              icon: Icon(
                _dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              ),
              onPressed: _toggleTheme,
            ),
          ],
        ),
        body: _loading
            ? Center(child: CircularProgressIndicator(color: _accent))
            : Column(
                children: [
                  _buildSelettoreVista(),
                  _buildStatoFilterBar(
                    scaduteCount: _scadenze
                        .where((s) => !s.eseguita && s.attiva && s.isScaduta)
                        .length,
                    eseguiteCount: _scadenze.where((s) => s.eseguita).length,
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: switch (_modalita) {
                        _ModalitaCalendario.lista => _buildVistaLista(),
                        _ModalitaCalendario.calendario =>
                          _buildVistaMeseGoogle(),
                        _ModalitaCalendario.anno => _buildVistaAnnoGoogle(),
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  @override
  Widget _buildSelettoreVista() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: _panel,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    for (final (mode, icon, label) in const [
                      (
                        _ModalitaCalendario.lista,
                        Icons.view_agenda_outlined,
                        'Agenda',
                      ),
                      (
                        _ModalitaCalendario.calendario,
                        Icons.calendar_month_outlined,
                        'Mese',
                      ),
                      (
                        _ModalitaCalendario.anno,
                        Icons.calendar_today_outlined,
                        'Anno',
                      ),
                    ])
                      Expanded(
                        child: Semantics(
                          selected: _modalita == mode,
                          button: true,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setState(() => _modalita = mode),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              decoration: BoxDecoration(
                                color: _modalita == mode
                                    ? _background
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _modalita == mode
                                      ? _line
                                      : Colors.transparent,
                                ),
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 3,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    icon,
                                    size: 15,
                                    color: _modalita == mode ? _accent : _muted,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: _modalita == mode
                                            ? _accent
                                            : _muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _today,
              style: OutlinedButton.styleFrom(
                foregroundColor: _ink,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                side: BorderSide(color: _line),
              ),
              child: const Text('Oggi'),
            ),
          ],
        ),
      );

  @override
  Widget _buildStatoFilterBar({
    required int scaduteCount,
    required int eseguiteCount,
  }) =>
      SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            for (final (status, label) in [
              (FiltroStatoReminder.tutte, 'Tutte'),
              (FiltroStatoReminder.attive, 'Attive'),
              (FiltroStatoReminder.scadute, 'Scadute ($scaduteCount)'),
              (FiltroStatoReminder.eseguite, 'Eseguite ($eseguiteCount)'),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  label: Text(label),
                  selected: _filtroStato == status,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: status == FiltroStatoReminder.scadute
                        ? (_dark ? Colors.red.shade200 : _rossoScadutaBordo)
                        : _ink,
                  ),
                  backgroundColor: _background,
                  selectedColor: _accent.withValues(alpha: .18),
                  side: BorderSide(
                      color: _filtroStato == status ? _accent : _line),
                  onSelected: (_) => setState(() {
                    _filtroStato = status;
                    _mostraEseguite = status == FiltroStatoReminder.eseguite;
                  }),
                ),
              ),
          ],
        ),
      );
}
