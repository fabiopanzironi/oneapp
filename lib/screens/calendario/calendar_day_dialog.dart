part of 'calendario_screen.dart';

mixin _CalendarDayDialog on _CalendarStateBase {
  @override
  Future<void> _mostraPopupAttivitaGiorno(DateTime giorno) async {
    final df = DateFormat('dd/MM/yyyy');
    final titoloGiorno = _formatGiornoEsteso(giorno);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final eventi = _eventiDelGiorno(giorno);
        final maxH = MediaQuery.of(ctx).size.height * 0.72;

        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              MediaQuery.of(ctx).viewPadding.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    const Icon(Icons.event_note, color: kAppPrimary, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titoloGiorno,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.bold,
                              color: _ink,
                            ),
                          ),
                          Text(
                            eventi.isEmpty
                                ? 'Nessuna attività programmata'
                                : (eventi.length == 1
                                    ? '1 attività programmata'
                                    : '${eventi.length} attività programmate'),
                            style: TextStyle(fontSize: 12.5, color: _muted),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: kAppPrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await _apriNuovaScadenza();
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Nuova'),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: Icon(Icons.close, color: _muted),
                      tooltip: 'Chiudi',
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const Divider(height: 18),
                if (eventi.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      children: [
                        Icon(
                          Icons.event_available,
                          size: 42,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          "Nessuna attività in questo giorno.\nPremi \"Nuova\" per aggiungerne una.",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: _muted, fontSize: 14),
                        ),
                      ],
                    ),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: eventi.length,
                      itemBuilder: (listCtx, i) {
                        final item = eventi[i];
                        return _buildScadenzaCard(
                          item,
                          df,
                          onTapOverride: () async {
                            Navigator.of(ctx).pop();
                            await _apriModifica(item);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
