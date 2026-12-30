part of 'sync_lan_screen.dart';

mixin _BackupExport on _DatabaseScreenStateBase {
  @override
  Future<void> _eseguiBackup() async {
    if (_backingUp || _importing || (!_includeData && !_includeSettings))
      return;
    final includeData = _includeData, includeSettings = _includeSettings;
    setState(() {
      _backingUp = true;
      _statusMessage = null;
    });
    try {
      final payload = <String, Object?>{
        'backupVersion': 2,
        'backupAt': DateTime.now().toIso8601String(),
        if (includeData) ...await AppDataBackup.capture(),
        if (includeSettings) 'userSettings': await UserSettingsBackup.capture(),
      };
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/ainapp_database_backup.json');
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(payload),
        flush: true,
      );
      await Share.shareXFiles([XFile(file.path)], text: 'Backup Ainapp');
      final dopo = await _aggiornaConteggi();
      if (!mounted) return;
      setState(() {
        _importedOk = true;
        _statusMessage =
            'Backup creato'
            '${includeData ? ' • Attività: ${dopo.attivitaCount} • Categorie: ${dopo.categorieCount}' : ''}'
            '${includeSettings ? ' • Impostazioni utente' : ''}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _importedOk = false;
        _statusMessage = 'Errore durante il backup: $e';
      });
    } finally {
      if (mounted) setState(() => _backingUp = false);
    }
  }

  @override
  Future<({bool data, bool settings, bool overwrite})?> _chiediOpzioniRestore({
    required bool hasData,
    required bool hasSettings,
  }) async {
    if (!mounted) return null;
    bool data = hasData, settings = hasSettings, overwrite = true;
    return showDialog<({bool data, bool settings, bool overwrite})>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          title: const Text('Restore'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Scegli cosa ripristinare dal file selezionato.'),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: data,
                  title: const Text('Dati dell’app'),
                  subtitle: Text(
                    hasData
                        ? 'Attività, categorie e dati presenti nel file'
                        : 'Non presenti in questo backup',
                  ),
                  onChanged: hasData
                      ? (v) => update(() => data = v ?? false)
                      : null,
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: settings,
                  title: const Text('Impostazioni utente'),
                  subtitle: Text(
                    hasSettings
                        ? 'Ordine, visibilità, icone, avvisi, vocali e obiettivi'
                        : 'Non presenti in questo backup',
                  ),
                  onChanged: hasSettings
                      ? (v) => update(() => settings = v ?? false)
                      : null,
                ),
                if (data)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: overwrite,
                    title: const Text('Sovrascrivi i dati esistenti'),
                    onChanged: (v) => update(() => overwrite = v ?? false),
                  ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    [
                      if (data)
                        overwrite
                            ? 'I dati delle sezioni presenti nel file sostituiranno quelli attuali.'
                            : 'I dati del file verranno aggiunti senza cancellare quelli attuali.',
                      if (settings) 'Le impostazioni selezionate sostituiranno le preferenze attuali.',
                      'Le autorizzazioni Android e l’account non vengono trasferiti.',
                    ].join('\n'),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF8D4B0B),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: !data && !settings
                  ? null
                  : () => Navigator.pop(ctx, (
                      data: data,
                      settings: settings,
                      overwrite: overwrite,
                    )),
              child: const Text('Restore'),
            ),
          ],
        ),
      ),
    );
  }
}
