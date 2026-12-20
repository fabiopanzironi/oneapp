part of 'sync_lan_screen.dart';

mixin _BackupExport on _DatabaseScreenStateBase {
  @override
  Future<void> _eseguiBackup() async {
    setState(() {
      _backingUp = true;
      _statusMessage = null;
    });

    try {
      final snap = await _aggiornaConteggi();
      final scadenze = snap.scadenze;
      if (scadenze.isEmpty) {
        if (!mounted) return;
        setState(() {
          _backingUp = false;
          _importedOk = false;
          _statusMessage = 'Non ci sono record da salvare nel backup.';
        });
        return;
      }

      final payload = {
        'backupAt': DateTime.now().toIso8601String(),
        'count': scadenze.length,
        'scadenze': scadenze.map((s) => s.toMap()).toList(),
      };
      final jsonText = const JsonEncoder.withIndent('  ').convert(payload);

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/oneapp_database_backup.json');
      await file.writeAsString(jsonText, flush: true);

      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Backup database OneApp',
      );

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

  @override
  Future<bool?> _chiediAvvisoBackupPrimaDiImport() async {
    if (!mounted) return false;
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Backup consigliato prima dell\'import'),
        content: const Text(
          'Prima di procedere con l\'importazione, ti consigliamo di fare prima il backup del database attuale.\n\n'
          'Vuoi annullare per fare prima il backup oppure procedere con l\'import?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Procedi con import'),
          ),
        ],
      ),
    );
  }
}
