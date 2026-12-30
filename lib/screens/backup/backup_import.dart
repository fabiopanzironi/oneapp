part of 'sync_lan_screen.dart';

mixin _BackupImport on _DatabaseScreenStateBase {
  @override
  Future<void> _avviaRestore() async {
    if (_backingUp || _importing || !mounted) return;
    setState(() {
      _importing = true;
      _importedOk = false;
      _statusMessage = null;
    });
    var dataCommitted = false, settingsCommitted = false;
    Map<String, Object>? oldSettings;
    var count = 0;
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.any,
        dialogTitle: 'Seleziona il file JSON del backup',
      );
      if (picked == null ||
          picked.files.isEmpty ||
          picked.files.single.path == null)
        return;
      final content = await File(picked.files.single.path!).readAsString();
      final raw = jsonDecode(content);
      final isCurrent = raw is Map && raw['backupVersion'] == 2;
      if (raw is Map && raw.containsKey('backupVersion') && !isCurrent) {
        throw const FormatException('Versione del backup non supportata.');
      }
      final hasSettings = isCurrent && raw.containsKey('userSettings');
      final hasData = !isCurrent || raw.containsKey('scadenze');
      if (!hasData && !hasSettings)
        throw const FormatException(
          'Il file non contiene dati o impostazioni.',
        );
      if (!mounted) return;
      final options = await _chiediOpzioniRestore(
        hasData: hasData,
        hasSettings: hasSettings,
      );
      if (options == null || !mounted) return;

      // Validate every selected section before any mutation.
      final data = options.data ? AppDataBackup.decode(content) : null;
      final settings = options.settings
          ? UserSettingsBackup.validate(raw['userSettings'])
          : null;
      final db = DatabaseHelper.instance;
      final previous =
          data != null && options.overwrite && !AlarmService.instance.isAndroid
          ? await db.getAllScadenze(includeTrash: true)
          : <Scadenza>[];

      if (settings != null) {
        oldSettings = await UserSettingsBackup.capture();
        await UserSettingsBackup.restore(settings);
        settingsCommitted = true;
      }
      if (data != null) {
        try {
          count = await db.restoreAppData(
            data,
            replaceExisting: options.overwrite,
          );
          dataCommitted = true;
        } catch (_) {
          if (settingsCommitted && oldSettings != null) {
            await UserSettingsBackup.restore(oldSettings);
            settingsCommitted = false;
          }
          rethrow;
        }
      }

      if (settingsCommitted) db.dbChangeNotifier.value++;
      for (final activity in previous) {
        if (activity.id != null)
          await AlarmService.instance.cancelAlarmForScadenza(activity.id!);
      }
      await AlarmService.instance.syncAllAlarmsFromDb();
      final after = await _aggiornaConteggi();
      if (!mounted) return;
      setState(() {
        _importedOk = true;
        _statusMessage =
            'Restore completato'
            '${dataCommitted ? ' • $count attività ${options.overwrite ? 'ripristinate' : 'aggiunte'} (totale: ${after.attivitaCount})' : ''}'
            '${settingsCommitted ? ' • Impostazioni utente' : ''}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _importedOk = dataCommitted || settingsCommitted;
        _statusMessage = _importedOk
            ? 'Ripristino parziale o aggiornamento avvisi non riuscito: $e'
            : 'Restore non riuscito. $e';
      });
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }
}
