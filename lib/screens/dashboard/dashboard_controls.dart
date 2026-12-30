part of 'dashboard_screen.dart';

mixin _DashboardControls on _DashboardStateBase {
  @override
  Widget _buildCampoRicercaTop() {
    return TextField(
      controller: _ricercaCtrl,
      autofocus: true,
      decoration: InputDecoration(
        hintText: 'Cerca titolo, categoria, riferimento o note...',
        prefixIcon: const Icon(Icons.search, color: kAppPrimary),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_testoRicerca.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.clear),
                tooltip: 'Cancella testo',
                onPressed: () => _ricercaCtrl.clear(),
              ),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'Chiudi ricerca',
              onPressed: _chiudiRicerca,
            ),
          ],
        ),
        filled: true,
        fillColor: Colors.grey.shade50,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: kAppPrimary, width: 1.5),
        ),
      ),
    );
  }

  @override
  Widget _buildMultiAlarmDashboardBanner(
    List<GruppoSveglieOrario> gruppiMultipli,
  ) {
    final primo = gruppiMultipli.first;
    final titoli = primo.scadenze.map((s) => s.titolo).join(' • ');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _rosaScadutaSfondo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _rossoScadutaBordo, width: 1.6),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.notifications_active,
              color: _rossoScadutaBordo,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Allerta: ${primo.count} sveglie alle ${primo.ora}',
                  style: const TextStyle(
                    color: _rossoScadutaTesto,
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  titoli,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _rossoScadutaBordo,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            onPressed: () =>
                _apriDialogDettaglioSveglieMultiple(gruppiMultipli),
            child: const Text('Gestisci', style: TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }

  @override
  Widget _buildStatoFilterBar({
    required int scaduteCount,
    required int eseguiteCount,
  }) => StatoFilterBar(
    filter: _filtroStato,
    showCompleted: _mostraEseguite,
    scaduteCount: scaduteCount,
    eseguiteCount: eseguiteCount,
    deletedCount: _deletedActivities.length,
    onChanged: (filter, showCompleted) => setState(() {
      _filtroStato = filter;
      _mostraEseguite = showCompleted;
    }),
  );

  @override
  Widget _summaryCard(
    String title,
    String value,
    Color bg,
    Color accent, {
    int scaduteCount = 0,
    String? extraInfo,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (scaduteCount > 0)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() {
                    _filtroStato = FiltroStatoReminder.scadute;
                    _mostraEseguite = false;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _rossoScadutaBordo,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$scaduteCount ${scaduteCount == 1 ? 'Scaduta !' : 'Scadute !'}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (extraInfo != null) ...[
            const SizedBox(height: 6),
            Text(
              extraInfo,
              style: TextStyle(
                color: accent.withValues(alpha: 0.85),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
