part of 'calendario_screen.dart';

mixin _CalendarControls on _CalendarStateBase {
  @override
  Widget build(BuildContext context) {
    _calendarIndex = ScadenzeCalendarIndex(_filteredActivities);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: OneAppTopHeader(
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

  @override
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

  @override
  Widget _buildStatoFilterBar({
    required int scaduteCount,
    required int eseguiteCount,
  }) => Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: StatoFilterBar(
      overdueTextColor: _rossoScadutaBordo,
      filter: _filtroStato,
      showCompleted: _mostraEseguite,
      scaduteCount: scaduteCount,
      eseguiteCount: eseguiteCount,
      onChanged: (filter, showCompleted) => setState(() {
        _filtroStato = filter;
        _mostraEseguite = showCompleted;
      }),
    ),
    );
}
