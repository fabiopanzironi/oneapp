part of 'calendario_screen.dart';

mixin _CalendarActivityTile on _CalendarStateBase {
  @override
  Widget _buildAttivitaIcona(Scadenza s) {
    final scaduta = s.isScaduta && !s.eseguita;
    final fallback = Icon(
      scaduta
          ? Icons.warning_amber_rounded
          : (s.isEntrata ? Icons.arrow_downward : Icons.event),
      color: s.eseguita ? Colors.grey : (scaduta ? _coloreEvento(s) : _accent),
      size: 32,
    );

    final path = (s.imagePath != null && s.imagePath!.trim().isNotEmpty)
        ? s.imagePath!.trim()
        : _categoryIcons[s.categoria.trim().toLowerCase()];
    if (path == null || path.trim().isEmpty) {
      return SizedBox(width: 40, height: 40, child: Center(child: fallback));
    }

    Widget img;
    if (_isAssetPath(path)) {
      img = Image.asset(
        _normalizePath(path),
        width: 40,
        height: 40,
        fit: BoxFit.contain,
        cacheWidth: 160,
        errorBuilder: (_, __, ___) => Center(child: fallback),
      );
    } else if (kIsWeb) {
      img = Image.network(
        path,
        width: 40,
        height: 40,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallback),
      );
    } else {
      final f = File(path);
      img = f.existsSync()
          ? Image.file(
              f,
              width: 40,
              height: 40,
              fit: BoxFit.contain,
              cacheWidth: 160,
              errorBuilder: (_, __, ___) => Center(child: fallback),
            )
          : Center(child: fallback);
    }

    return SizedBox(width: 40, height: 40, child: Center(child: img));
  }

  @override
  Widget _buildScadenzaCard(
    Scadenza s,
    DateFormat df, {
    VoidCallback? onTapOverride,
  }) {
    final scaduta = s.isScaduta && !s.eseguita;
    final color = _coloreEvento(s);
    return Card(
      elevation: 0,
      color: _panel,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: _line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTapOverride ?? () => _apriModifica(s),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            children: [
              SizedBox(
                width: 47,
                child: Text(
                  s.oraSveglia,
                  style: TextStyle(
                    color: _muted,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
              Container(
                width: 3,
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 10),
              _buildAttivitaIcona(s),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.titolo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _ink,
                        decoration:
                            s.eseguita ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${s.categoria}${s.importo != null ? ' · ${s.importoFormattato}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                    if (scaduta)
                      Text(
                        'Scaduta · ${s.giorniRitardo} gg',
                        style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (s.eseguita)
                      Text(
                        'Eseguita',
                        style: TextStyle(color: _muted, fontSize: 11),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: _muted, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget _buildVistaLista() {
    final df = DateFormat('dd/MM/yyyy');
    final lista = _scadenzeOrdinate;
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: lista.length + 1,
      itemBuilder: (_, i) {
        if (i == 0)
          return Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Agenda',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _apriNuovaScadenza,
                    icon: Icon(Icons.add, color: _accent),
                    label: Text('Nuova', style: TextStyle(color: _accent)),
                  ),
                ],
              ),
              if (lista.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'Nessuna attività in calendario',
                    style: TextStyle(color: _muted),
                  ),
                ),
            ],
          );
        final s = lista[i - 1];
        final header =
            i == 1 || !_stessoGiorno(lista[i - 2].dataScadenza, s.dataScadenza);
        final today = _stessoGiorno(s.dataScadenza, DateTime.now());
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (header)
              Padding(
                padding: const EdgeInsets.only(top: 18, bottom: 10),
                child: Text(
                  today
                      ? 'Oggi · ${_formatGiornoEsteso(s.dataScadenza)}'
                      : _formatGiornoEsteso(s.dataScadenza),
                  style: TextStyle(
                    color: today ? _accent : _ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            _buildScadenzaCard(s, df),
          ],
        );
      },
    );
  }
}
