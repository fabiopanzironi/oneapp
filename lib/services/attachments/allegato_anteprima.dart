part of 'allegato_attivita_helper.dart';

class _AllegatoAnteprima {
  /// Apre il file allegato tramite canale nativo se disponibile, oppure usa un visualizzatore interno
  /// senza mostrare messaggi che richiedono modifiche XML.
  static Future<void> apriAllegatoConProgramma(
    BuildContext context,
    String? rawPath,
  ) async {
    if (kIsWeb) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Apertura allegati locali non supportata su Web.')),
      );
      return;
    }

    final resolvedPath = await AllegatoAttivitaHelper.risolviPercorsoAllegato(rawPath);
    if (resolvedPath == null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File allegato non trovato sul dispositivo.')),
      );
      return;
    }

    final ext = p.extension(resolvedPath).replaceAll('.', '').toLowerCase();
    final mime = AllegatoAttivitaHelper.mimeTypeForExtension(ext);

    try {
      final result = await OpenFilex.open(
        resolvedPath,
        type: mime == '*/*' ? null : mime,
      );
      if (result.type == ResultType.done) return;
    } catch (_) {}

    try {
      final opened = await AllegatoAttivitaHelper._openFileChannel.invokeMethod<bool>(
        'openFile',
        {
          'path': resolvedPath,
          'mimeType': mime,
        },
      );
      if (opened == true) return;
    } on MissingPluginException {
      // Fallback interno senza mostrare messaggi sull'XML
    } catch (_) {
      // Fallback interno se il canale nativo non è ancora attivo
    }

    if (!context.mounted) return;
    await _mostraAnteprimaInterna(context, resolvedPath, ext);
  }

  static Future<void> _mostraAnteprimaInterna(
    BuildContext context,
    String filePath,
    String ext,
  ) async {
    final fileName = p.basename(filePath);
    final isImage = ['png', 'jpg', 'jpeg', 'webp', 'gif'].contains(ext);
    final isText = ['txt', 'html', 'htm', 'csv', 'json', 'md', 'log', 'xml'].contains(ext);

    String? textContent;
    if (isText) {
      try {
        final raw = await File(filePath).readAsString();
        textContent = raw.length > 15000 ? '${raw.substring(0, 15000)}\n... [contenuto troncato]' : raw;
      } catch (_) {
        textContent = null;
      }
    }

    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          fileName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isImage)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(filePath),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Text("Impossibile caricare l'anteprima immagine."),
                    ),
                  )
                else if (textContent != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: SelectableText(
                      textContent,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    ),
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Formato: .${ext.isEmpty ? 'file' : ext}'),
                      const SizedBox(height: 6),
                      const Text(
                        'Percorso salvato sul dispositivo:',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        filePath,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: filePath));
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Percorso copiato negli appunti')),
                );
              }
            },
            child: const Text('Copia percorso'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Chiudi'),
          ),
        ],
      ),
    );
  }

}
