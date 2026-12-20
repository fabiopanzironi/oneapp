part of 'modifica_scadenza_screen.dart';

mixin _EditActivityAttachments on _EditActivityStateBase {
  @override
  Future<void> _verificaAllegatoSuDisco() async {
    final updatedPaths = <String>[];
    final existsMap = <String, bool>{};
    for (final raw in _allegatiPaths) {
      final resolved = await AllegatoAttivitaHelper.risolviPercorsoAllegato(raw);
      if (resolved != null) {
        if (!updatedPaths.contains(resolved)) {
          updatedPaths.add(resolved);
        }
        existsMap[resolved] = true;
      } else {
        if (!updatedPaths.contains(raw)) {
          updatedPaths.add(raw);
        }
        existsMap[raw] = false;
      }
    }
    if (!mounted) return;
    setState(() {
      _allegatiPaths = updatedPaths.take(AllegatoAttivitaHelper.maxAllegati).toList();
      _allegatiEsistentiSuDisco = existsMap;
    });
  }

  @override
  Future<void> _scegliAllegato({int? replaceIndex}) async {
    if (replaceIndex == null && _allegatiPaths.length >= AllegatoAttivitaHelper.maxAllegati) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Puoi allegare al massimo 3 file per attività.')),
      );
      return;
    }
    try {
      final saved = await AllegatoAttivitaHelper.scegliESalvaAllegato(context: context);
      if (saved != null && mounted) {
        setState(() {
          if (replaceIndex != null && replaceIndex >= 0 && replaceIndex < _allegatiPaths.length) {
            _allegatiPaths[replaceIndex] = saved;
          } else if (_allegatiPaths.length < AllegatoAttivitaHelper.maxAllegati) {
            _allegatiPaths.add(saved);
          }
          _allegatiAperti = true;
          _allegatiEsistentiSuDisco[saved] = true;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  @override
  Future<void> _apriOCondividiAllegato(String rawPath, int index) async {
    if (rawPath.trim().isEmpty) return;

    final resolved = await AllegatoAttivitaHelper.risolviPercorsoAllegato(rawPath);
    if (!mounted) return;

    if (resolved == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File allegato non trovato sul dispositivo.')),
      );
      return;
    }

    final nomeFile = p.basename(resolved);
    final azione = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Text(
                  nomeFile,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  'Cosa vuoi fare con questo allegato?',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.open_in_new, color: Color(0xFF1565C0)),
                title: const Text('Apri file'),
                subtitle: const Text('Apre con app esterna o anteprima interna'),
                onTap: () => Navigator.pop(ctx, 'apri'),
              ),
              ListTile(
                leading: const Icon(Icons.share_outlined, color: Color(0xFF1565C0)),
                title: const Text('Invia / Condividi ad altra app'),
                subtitle: const Text('Apre il menu di condivisione del dispositivo'),
                onTap: () => Navigator.pop(ctx, 'invia'),
              ),
              ListTile(
                leading: const Icon(Icons.attach_file, color: Color(0xFF1565C0)),
                title: const Text('Riallega / Sostituisci file'),
                subtitle: const Text('Sceglie un nuovo file o immagine'),
                onTap: () => Navigator.pop(ctx, 'riallega'),
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || azione == null) return;

    if (azione == 'apri') {
      await AllegatoAttivitaHelper.apriAllegatoConProgramma(context, resolved);
    } else if (azione == 'invia') {
      await Share.shareXFiles(
        [XFile(resolved)],
        text: nomeFile,
      );
    } else if (azione == 'riallega') {
      await _scegliAllegato(replaceIndex: index);
    }
  }
}
