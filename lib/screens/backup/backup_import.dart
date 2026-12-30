part of 'sync_lan_screen.dart';

mixin _BackupImport on _DatabaseScreenStateBase {
  @override
  Future<void> _avviaRestore() async {
    if (_backingUp || _importing || !mounted) return;
    final overwrite = await _chiediOpzioniRestore();
    if (!mounted || overwrite == null) return;
    setState(() { _importing = true; _importedOk = false; _statusMessage = null; });
    var committed = false;
    var count = 0;
    try {
      final picked = await FilePicker.platform.pickFiles(type: FileType.any, dialogTitle: 'Seleziona il file JSON del backup');
      if (picked == null || picked.files.isEmpty || picked.files.single.path == null || picked.files.single.path!.isEmpty) {
        if (mounted) setState(() => _statusMessage = 'Restore annullato: nessun file selezionato. Nessun dato modificato.');
        return;
      }
      final content = await File(picked.files.single.path!).readAsString();
      // Entire file validated before any database mutation, including in overwrite mode.
      final activities = ActivityBackupCodec.decode(content);
      final raw=jsonDecode(content);
      final descriptions=<String,String>{};
      if(raw is Map && raw['categoryDescriptions'] is Map){
        for(final entry in (raw['categoryDescriptions'] as Map).entries){
          if(entry.key is! String || entry.value is! String) throw const FormatException('Descrizione categoria non valida.');
          descriptions[entry.key as String]=entry.value as String;
        }
      }
      final db = DatabaseHelper.instance;
      final previous = overwrite && !AlarmService.instance.isAndroid ? await db.getAllScadenze(includeTrash: true) : <Scadenza>[];
      count = await db.restoreActivitiesFromBackup(activities, replaceExisting: overwrite);
      committed = true;
      for(final entry in descriptions.entries){await db.setCategoryDescription(entry.key,entry.value);}
      for (final activity in previous) {
        if (activity.id != null) await AlarmService.instance.cancelAlarmForScadenza(activity.id!);
      }
      await AlarmService.instance.syncAllAlarmsFromDb();
      final after = await _aggiornaConteggi();
      if (!mounted) return;
      setState(() {
        _importedOk = true;
        _statusMessage = overwrite ? 'Restore completato ($count attività ripristinate) • Attività: ${after.attivitaCount}' : 'Restore completato ($count attività aggiunte) • Attività: ${after.attivitaCount}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _importedOk = committed;
        _statusMessage = committed ? 'Restore completato ($count attività). Aggiornamento conteggi o avvisi non riuscito: $e' : 'Restore non riuscito. Nessuna attività è stata modificata. $e';
      });
    } finally { if (mounted) setState(() => _importing = false); }
  }
}
