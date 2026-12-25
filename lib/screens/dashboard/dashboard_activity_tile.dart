part of 'dashboard_screen.dart';

mixin _DashboardActivityTile on _DashboardStateBase {
  @override
  Widget _leadingScadenza(Scadenza s) {
    final tint = _coloreIconaScadenza(s);
    final scaduta = _isScaduta(s) && !s.eseguita;

    final fallbackIcon = Icon(
      scaduta
          ? Icons.warning_amber_rounded
          : (((s.svegliaAttiva || s.svegliaAnticipoAttiva) && s.attiva)
                ? Icons.alarm
                : (s.isEntrata ? Icons.arrow_downward : Icons.credit_card)),
      color: tint,
      size: 34,
    );

    final path = (s.imagePath != null && s.imagePath!.trim().isNotEmpty)
        ? s.imagePath!.trim()
        : _categoryIcons[s.categoria.trim().toLowerCase()];
    if (path == null || path.trim().isEmpty) {
      return SizedBox(
        width: 44,
        height: 44,
        child: Center(child: fallbackIcon),
      );
    }

    final isAsset = _isAssetPath(path);
    Widget imgWidget;
    if (isAsset) {
      imgWidget = Image.asset(
        _normalizePath(path),
        width: 44,
        height: 44,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallbackIcon),
      );
    } else if (kIsWeb) {
      imgWidget = Image.network(
        path,
        width: 44,
        height: 44,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallbackIcon),
      );
    } else {
      imgWidget = Image.file(
        File(path),
        width: 44,
        height: 44,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: fallbackIcon),
      );
    }

    return SizedBox(width: 44, height: 44, child: Center(child: imgWidget));
  }

  @override
  Widget _deletedActivityTile(Scadenza s) {
    final df = DateFormat('dd/MM/yyyy');
    final deleted = s.deletedAt?.toLocal();
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        child: Row(
          children: [
            Opacity(opacity: 0.65, child: _leadingScadenza(s)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.titolo,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${s.categoria} • Scade ${df.format(s.dataScadenza)}',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  if (deleted != null)
                    Text(
                      'Eliminata il ${df.format(deleted)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Ripristina ${s.titolo}',
              style: IconButton.styleFrom(
                foregroundColor: kAppPrimary,
                side: const BorderSide(color: Color(0xFFC6D9F4)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              onPressed: _restoring.contains(s.id)
                  ? null
                  : () => _restoreFromTrash(s),
              icon: const Icon(Icons.restore),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget _scadenzaTile(Scadenza s) {
    final df = DateFormat('dd/MM/yyyy');
    final scaduta = _isScaduta(s) && !s.eseguita;
    final ritardo = s.giorniRitardo;
    final statoTag = !s.attiva ? ' • Disattivata' : '';
    final importoTesto = _testoImportoChiaro(s);

    final ritardoLabel = scaduta
        ? ' • Scaduta ${ritardo == 1 ? '1 giorno fa' : '$ritardo giorni fa'}'
        : '';

    final importoSegmento = importoTesto.isNotEmpty ? ' • $importoTesto' : '';
    final infoEstesa =
        '${s.categoria} • Scade ${df.format(s.dataScadenza)}$ritardoLabel$importoSegmento$statoTag';

    return Card(
      color: scaduta ? _rosaScadutaSfondo : Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: scaduta ? _rossoScadutaBordo : Colors.grey.shade300,
          width: scaduta ? 1.8 : 1.0,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _modificaScadenza(s),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _leadingScadenza(s),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.titolo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w700,
                              color: scaduta
                                  ? _rossoScadutaTesto
                                  : Colors.black87,
                              decoration: (s.eseguita || !s.attiva)
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        if (scaduta) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _rossoScadutaBordo,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Scaduta',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      infoEstesa,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scaduta
                            ? _rossoScadutaTesto
                            : Colors.grey.shade700,
                        fontWeight: scaduta
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                    if (scaduta && s.svegliaAttiva && s.attiva) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.alarm_on,
                            size: 14,
                            color: _rossoScadutaBordo,
                          ),
                          const SizedBox(width: 4),
                          Expanded(child: Text(
                            _ripetiSveglieScadute
                                ? 'Allarme giornaliero attivo ore ${s.oraSveglia}'
                                : 'Sveglia impostata ore ${s.oraSveglia}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: _rossoScadutaBordo,
                              fontWeight: FontWeight.w600,
                            ),
                          )),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (ActivityMaps.uriFor(s.mapsLocation) != null)
                IconButton(
                  tooltip: 'Apri in Google Maps',
                  color: kAppPrimary,
                  iconSize: 26,
                  icon: const Icon(Icons.location_on_outlined),
                  onPressed: () => ActivityMaps.open(context, s.mapsLocation),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
