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
          if (viewingTrash) return _corrispondeRicerca(s);
          if (_filtroCategoria != 'Tutte' && s.categoria != _filtroCategoria) {
            return false;
          }
          if (!_corrispondeRicerca(s)) {
            return false;
          }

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
      if (AlarmService.instance.isAndroid)
        ValueListenableBuilder<String?>(
          valueListenable: AlarmService.instance.androidError,
          builder: (context, error, _) {
            final missing = _androidAlertStatus.values.any((v) => !v);
            if (!missing && error == null) return const SizedBox.shrink();
            return Card(
              color: const Color(0xFFFFF3E0),
              child: ListTile(
                leading: const Icon(Icons.warning_amber_rounded),
                title: const Text('Verifica notifiche e sveglie Android'),
                subtitle: Text(
                  error ?? 'Abilita i permessi necessari per ricevere tutti gli avvisi.',
                ),
                trailing: const Icon(Icons.settings),
                onTap: _apriDialogImpostazioniAvvisi,
              ),
            );
          },
        ),
      if (_ricercaAperta) ...[
        _buildCampoRicercaTop(),
        const SizedBox(height: 12),
      ],
      if (!viewingTrash && gruppiMultipli.isNotEmpty) ...[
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
                        _deletedActivities.isEmpty ? 'Il cestino è vuoto' : 'Nessuna attività eliminata corrisponde alla ricerca',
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
                            ? 'Nessun risultato per "${_testoRicerca.trim()}" tra descrizione e note.'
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
        actions: [
          IconButton(
            icon: Icon(_ricercaAperta ? Icons.search_off : Icons.search),
            tooltip: 'Cerca attività',
            onPressed: _ricercaAperta ? _chiudiRicerca : _attivaRicerca,
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: Icon(
                  scaduteList.isNotEmpty
                      ? Icons.notifications_active
                      : Icons.notifications_outlined,
                ),
                tooltip: 'Alert e sveglie attive',
                onPressed: () {
                  if (gruppiSveglieOggi.isNotEmpty) {
                    _apriDialogDettaglioSveglieMultiple(gruppiSveglieOggi);
                  } else {
                    setState(() {
                      _filtroStato = FiltroStatoReminder.scadute;
                      _mostraEseguite = false;
                    });
                  }
                },
              ),
              if (scaduteList.isNotEmpty)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: _rossoScadutaBordo,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${scaduteList.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Impostazioni',
            onSelected: (value) async {
              if (value == 'database') {
                widget.onOpenSync();
              } else if (value == 'impostazioni_avvisi') {
                await _apriImpostazioni();
              } else if (value == 'categorie') {
                if (widget.onOpenCategories != null) { widget.onOpenCategories!(); } else { await CategoryService.instance.showManageCategoriesDialog(context); if (mounted) await _loadData(); }
              } else if (value == 'account') {
                final updated = await showAccountSettingsDialog(context);
                if (!mounted || !context.mounted) return;
                if (updated) {
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Account aggiornato.')),
                  );
                }
              } else if (value == 'registrazione') {
                widget.onOpenRegistration();
              }
            },
            itemBuilder: (_) {
              final registrato = RegistrationService.instance.isRegistered;
              return [
                const PopupMenuItem<String>(
                  value: 'database',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.storage, color: kAppPrimary),
                    title: Text('Backup e Restore'),
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'impostazioni_avvisi',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.settings_outlined, color: kAppPrimary),
                    title: Text('Impostazioni'),
                  ),
                ),
                const PopupMenuItem<String>(value: 'categorie', child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(Icons.folder_outlined, color: kAppPrimary), title: Text('Categorie'))),
                PopupMenuItem<String>(
                  value: 'account',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.manage_accounts,
                      color: kAppPrimary,
                    ),
                    title: Text(
                      registrato ? 'Account (attivo)' : 'Account / Registrati',
                    ),
                  ),
                ),
              ];
            },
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
