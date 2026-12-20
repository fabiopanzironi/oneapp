part of 'calendario_screen.dart';

mixin _CalendarActivityTile on _CalendarStateBase {
  @override
  Widget _buildAttivitaIcona(Scadenza s) {
    final scaduta = s.isScaduta && !s.eseguita;
    final fallback = Icon(
      scaduta
          ? Icons.warning_amber_rounded
          : (s.isEntrata ? Icons.arrow_downward : Icons.event),
      color: s.eseguita ? Colors.grey : (scaduta ? _rossoScadutaBordo : kAppPrimary),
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
    final ritardo = s.giorniRitardo;
    final ritardoTxt = scaduta ? ' • Scaduta $ritardo gg fa' : '';

    return Card(
      color: scaduta ? _rosaScadutaSfondo : Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: scaduta ? _rossoScadutaBordo : Colors.grey.shade300,
          width: scaduta ? 1.6 : 1.0,
        ),
      ),
      child: ListTile(
        onTap: onTapOverride ?? () => _apriModifica(s),
        leading: _buildAttivitaIcona(s),
        title: Text(
          s.titolo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: scaduta ? _rossoScadutaBordo : Colors.black87,
            decoration: s.eseguita ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          '${df.format(s.dataScadenza)} (${s.oraSveglia})$ritardoTxt • ${s.categoria}${s.importo != null ? ' • ${s.importoFormattato}' : ''}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: scaduta ? _rossoScadutaBordo : null,
            fontWeight: scaduta ? FontWeight.w600 : null,
          ),
        ),
        trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.black45),
      ),
    );
  }

  @override
  Widget _buildVistaLista() {
    final df = DateFormat('dd/MM/yyyy');
    final lista = _scadenzeOrdinate;

    if (lista.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          Center(child: Text('Nessuna scadenza in calendario')),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: lista.length,
      itemBuilder: (ctx, i) {
        final s = lista[i];
        final mostraDataHeader =
            i == 0 || !_stessoGiorno(lista[i - 1].dataScadenza, s.dataScadenza);
        final isOggi = _stessoGiorno(s.dataScadenza, DateTime.now());
        final scaduta = s.isScaduta && !s.eseguita;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (mostraDataHeader)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 12, bottom: 6),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: scaduta
                            ? _rossoScadutaBordo
                            : (isOggi ? const Color(0xFF1A73E8) : const Color(0xFFE3F2FD)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isOggi ? 'Oggi • ${df.format(s.dataScadenza)}' : df.format(s.dataScadenza),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: (isOggi || scaduta) ? Colors.white : kAppPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            _buildScadenzaCard(s, df),
          ],
        );
      },
    );
  }
}
