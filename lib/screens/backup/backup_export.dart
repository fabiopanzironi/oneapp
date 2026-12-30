part of 'sync_lan_screen.dart';

mixin _BackupExport on _DatabaseScreenStateBase {
  @override
  Future<void> _eseguiBackup() async {
    setState(() {
      _backingUp = true;
      _statusMessage = null;
    });

    try {
      final scadenze = await DatabaseHelper.instance.getAllScadenze(
        includeTrash: true,
      );
      if (scadenze.isEmpty) {
        if (!mounted) return;
        setState(() {
          _backingUp = false;
          _importedOk = false;
          _statusMessage = 'Non ci sono record da salvare nel backup.';
        });
        return;
      }

      final descriptions=<String,String>{};
      for(final name in scadenze.map((s)=>s.categoria).toSet()){descriptions[name]=await DatabaseHelper.instance.getCategoryDescription(name);}
      final payload = {
        'categoryDescriptions': descriptions,
        'backupAt': DateTime.now().toIso8601String(),
        'count': scadenze.length,
        'scadenze': scadenze.map((s) => s.toMap()).toList(),
      };
      final jsonText = const JsonEncoder.withIndent('  ').convert(payload);

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/ainapp_database_backup.json');
      await file.writeAsString(jsonText, flush: true);

      await Share.shareXFiles([
        XFile(file.path),
      ], text: 'Backup database Ainapp');

      final dopo = await _aggiornaConteggi();

      if (!mounted) return;
      setState(() {
        _backingUp = false;
        _importedOk = true;
        _statusMessage =
            'Backup completato • Attività: ${dopo.attivitaCount} • Categorie: ${dopo.categorieCount}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _backingUp = false;
        _importedOk = false;
        _statusMessage = 'Errore durante il backup: $e';
      });
    }
  }

  /// true = overwrite, false = append, null = cancel.
  @override
  Future<bool?> _chiediOpzioniRestore() async {
    if (!mounted) return null;
    bool overwrite = true;
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        title: const Text('Restore'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Seleziona il file di backup da ripristinare.'),
          const SizedBox(height: 8),
          const Text('Ti consigliamo di salvare prima un backup dei dati attuali.', style: TextStyle(color: Colors.black54, fontSize: 13)),
          const SizedBox(height: 20),
          Container(decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(12)), child: CheckboxListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 6),
            controlAffinity: ListTileControlAffinity.leading,
            value: overwrite,
            title: const Text('Sovrascrivi i dati esistenti', style: TextStyle(fontWeight: FontWeight.w600,fontSize: 14.5)),
            onChanged: (value) => update(() => overwrite = value ?? false),
          )),
          const SizedBox(height: 14),
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: overwrite ? const Color(0xFFFFF3E0) : const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(11)), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(overwrite ? Icons.warning_amber_rounded : Icons.check_circle_outline, color: overwrite ? const Color(0xFF8D4B0B) : const Color(0xFF1B5E20)),
            const SizedBox(width: 8),
            Expanded(child: Text(overwrite ? 'Le attività esistenti saranno sostituite con quelle del backup.' : 'Le attività esistenti saranno mantenute. Le attività del backup verranno aggiunte.', style: TextStyle(fontSize: 13, color: overwrite ? const Color(0xFF8D4B0B) : const Color(0xFF1B5E20)))),
          ])),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(ctx, overwrite), child: const Text('Restore')),
        ],
      )),
    );
  }
}
