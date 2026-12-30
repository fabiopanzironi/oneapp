part of 'dashboard_screen.dart';

mixin _DashboardLayout on _DashboardStateBase {
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final oggi = DateTime(now.year, now.month, now.day);

    final aperteAttive = _scadenze
        .where((s) => !s.eseguita && s.attiva)
        .toList();
    final scaduteList = aperteAttive.where((s) => s.isScaduta).toList();
    final eseguiteList = _scadenze.where((s) => s.eseguita).toList();

    final inAllerta = aperteAttive.where((s) {
      final d = DateTime(
        s.dataScadenza.year,
        s.dataScadenza.month,
        s.dataScadenza.day,
      );
      return d.difference(oggi).inDays <= 7;
    }).length;

    final gruppiSveglieOggi = AlarmService.instance
        .raggruppaSveglieAttiveOggiPerOrario(
          _scadenze,
          ripetiScadute: _ripetiSveglieScadute,
        );
    final gruppiMultipli = gruppiSveglieOggi.where((g) => g.count > 1).toList();

    final viewingTrash = _filtroStato == FiltroStatoReminder.eliminate;
    final filteredRaw =
        (viewingTrash ? _deletedActivities : _scadenze).where((s) {
          if (!_corrispondeCategoria(s)) return false;
          if (viewingTrash) return _corrispondeRicerca(s);
          if (!_corrispondeRicerca(s)) {
            return false;
          }

          if (_ricercaAperta && _testoRicerca.trim().isNotEmpty) return true;
          if (s.eseguita) {
            return _filtroStato == FiltroStatoReminder.eseguite ||
                _mostraEseguite;
          }

          switch (_filtroStato) {
            case FiltroStatoReminder.tutte:
              return true;
            case FiltroStatoReminder.attive:
              return s.attiva && !s.isScaduta;
            case FiltroStatoReminder.scadute:
              return s.attiva && s.isScaduta;
            case FiltroStatoReminder.eseguite:
            case FiltroStatoReminder.eliminate:
              return false;
          }
        }).toList();
    final filtrate = viewingTrash ? (filteredRaw..sort((a,b) => b.deletedAt!.compareTo(a.deletedAt!))) : _dashboardOrdered(filteredRaw);

    final headerItems = <Widget>[
      if (_ricercaAperta) ...[
        _buildCampoRicercaTop(),
        if (!viewingTrash && _scadenze.any((s) => s.importo != null && s.importo!.isFinite && s.importo! >= 0 && _corrispondeCategoria(s) && _corrispondeRicerca(s)))
          OutlinedButton.icon(icon:const Icon(Icons.assessment_outlined),label:Text('Report risultati (${_scadenze.where((s)=>s.importo!=null && s.importo!.isFinite && s.importo!>=0 && _corrispondeCategoria(s) && _corrispondeRicerca(s)).length})'),
            onPressed:() async {
              await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>ActivityReport(query:_testoRicerca, dashboardCategories: Set<String>.of(_filtroCategorie))));
              if(mounted) await _loadData();
            }),
        const SizedBox(height: 12),
      ],
      if (!viewingTrash && _allertaMultiplaAvvio && gruppiMultipli.isNotEmpty) ...[
        _buildMultiAlarmDashboardBanner(gruppiMultipli),
        const SizedBox(height: 12),
      ],
      if (viewingTrash)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F5F7),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Attività eliminate',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF455A64),
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Puoi recuperarle in qualsiasi momento.',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              ),
              Text(
                '${_deletedActivities.length}',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF455A64),
                ),
              ),
            ],
          ),
        )
      else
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
      if (viewingTrash) ...[
        const Text(
          'Cestino',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 5),
        const Text(
          'Le attività eliminate non generano avvisi.',
          style: TextStyle(color: Colors.black54, fontSize: 13),
        ),
        const SizedBox(height: 12),
      ],
    ];
    final emptyState = filtrate.isEmpty
        ? (viewingTrash
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.delete_outline,
                        size: 48,
                        color: Colors.blueGrey,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _deletedActivities.isEmpty ? 'Il cestino è vuoto' : 'Nessuna attività eliminata corrisponde ai filtri',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                )
              : Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 48,
                    horizontal: 20,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.inbox_outlined,
                        size: 48,
                        color: kAppPrimary,
                      ),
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
                            ? 'Nessun risultato per "${_testoRicerca.trim()}" tra titolo, categoria, riferimento e note.'
                            : (eseguiteList.isNotEmpty && !_mostraEseguite
                                  ? 'Le attività eseguite (${eseguiteList.length}) sono nascoste di default. Usa il filtro "Eseguite" per vederle.'
                                  : 'Tocca "Nuova Scadenza" in basso per inserire un promemoria.'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                  ),
                ))
        : null;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: OneAppTopHeader(
        enableCardToggle: false,
        enableAdminAccess: true,
        actions: [
          IconButton(
            tooltip: _filtroCategorie.isEmpty
                ? 'Filtra per categoria'
                : 'Filtra per categoria (${_filtroCategorie.length} selezionate)',
            onPressed: _apriFiltroCategorie,
            icon: Badge(
              isLabelVisible: _filtroCategorie.isNotEmpty,
              label: Text('${_filtroCategorie.length}'),
              child: Icon(
                _filtroCategorie.isEmpty ? Icons.filter_alt_outlined : Icons.filter_alt,
                color: kAppPrimary,
              ),
            ),
          ),
          IconButton(
            icon: Icon(_ricercaAperta ? Icons.search_off : Icons.search),
            tooltip: 'Cerca attività',
            onPressed: _ricercaAperta ? _chiudiRicerca : _attivaRicerca,
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              Semantics(
                button:true,label:'Notifiche e sveglie. Tieni premuto per disattivare quelle scadute.',
                child:InkResponse(
                  onTap:_openNotificationHistory,
                  onLongPress:_offerDisableExpiredAlarms,
                  radius:24,
                  child:SizedBox(width:48,height:48,child:Center(child:Icon(
                    _unread>0?Icons.notifications_active:Icons.notifications_outlined,
                    color:kAppPrimary,
                  ))),
                ),
              ),
              if (_unread > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: IgnorePointer(child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: _rossoScadutaBordo,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$_unread',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )),
                ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: RefreshIndicator(
              onRefresh: () => _loadData(checkStartupMultiAlarm: false),
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification.depth != 0) return false;
                  if (notification is ScrollStartNotification && !_scrolling) setState(() => _scrolling = true);
                  if (notification is ScrollEndNotification && _scrolling) setState(() => _scrolling = false);
                  return false;
                },
                child: ListView.builder(
                key: _dashboardListKey,
                controller: _dashboardScroll,
                padding: const EdgeInsets.all(16),
                itemCount:
                    headerItems.length +
                    (filtrate.isEmpty ? 1 : filtrate.length) +
                    1,
                itemBuilder: (context, index) {
                  if (index < headerItems.length) return headerItems[index];
                  final activityIndex = index - headerItems.length;
                  if (filtrate.isEmpty && activityIndex == 0)
                    return emptyState!;
                  if (activityIndex < filtrate.length) {
                    final activity = filtrate[activityIndex];
                    if (viewingTrash)
                      return KeyedSubtree(
                        key: ValueKey(activity.id),
                        child: _deletedActivityTile(activity),
                      );
                    return Column(key: ValueKey('row-${activity.id}'), children: [
                      _dropGap(activityIndex, filtrate),
                      ActivityTrashDraggable(
                      key: ValueKey(activity.id),
                      activity: activity,
                      enabled: !_movingToTrash && !_reordering,
                      onStarted: () => _startTrashDrag(activity),
                      onEnded: _endTrashDrag,
                      onUpdate: _updateDragScroll,
                      child: _scadenzaTile(activity),
                    ),
                    if (activityIndex == filtrate.length - 1) _dropGap(filtrate.length, filtrate),
                    ]);
                  }
                  return const SizedBox(height: 80);
                },
              ),
              ),
            ),
          ),
          if (_draggedActivity != null)
            Align(
              alignment: Alignment.centerRight,
              child: ActivityTrashTarget(onDropped: _moveToTrash),
            ),
          if (_trashToastText != null && _draggedActivity == null)
            Positioned(
              left: 16,
              right: 16,
              bottom: viewingTrash ? 16 : 94,
              child: Semantics(
                liveRegion: true,
                child: Material(
                  color: const Color(0xFF30343B),
                  elevation: 5,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(
                      children: [
                        Icon(_trashToastSuccess ? Icons.check_circle_outline : Icons.delete_outline,
                          color: _trashToastSuccess ? const Color(0xFF9FE0A8) : Colors.white),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_trashToastText!,
                          style: const TextStyle(color: Colors.white, fontSize: 14))),
                        if (_trashToastAction != null)
                          TextButton(
                            style: TextButton.styleFrom(foregroundColor: const Color(0xFFA7D1FF)),
                            onPressed: _trashToastAction,
                            child: const Text('Ripristina', style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: viewingTrash || _scrolling || _draggedActivity != null
          ? null
          : Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewPadding.bottom + 8,
              ),
              child: FloatingActionButton.extended(
                onPressed: () async {
                  final created = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => const NuovaScadenzaScreen(),
                    ),
                  );
                  if (created == true) {
                    await _loadData();
                  }
                },
                icon: const Icon(Icons.add),
                label: const Text(
                  'Nuova attività',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
    );
  }
}
