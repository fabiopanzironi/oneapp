part of 'sync_lan_screen.dart';

mixin _BackupReset on _DatabaseScreenStateBase {
  @override
  Future<void> _apriDialogResetTotale() async {
    if (!mounted) return;
    bool deleteActivities = true;
    bool deleteCategories = true;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Reset totale database'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFFB300)),
                  ),
                  child: const Text(
                    'Attenzione: l\'operazione eliminerà i dati selezionati e reinizializzerà il database. Ti invitiamo a eseguire prima un Backup.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _backingUp
                        ? null
                        : () async {
                            Navigator.of(ctx).pop(false);
                            await _eseguiBackup();
                          },
                    icon: const Icon(Icons.backup_outlined, size: 18),
                    label: const Text('Esegui prima un backup'),
                  ),
                ),
                const Divider(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Elimina attività'),
                  subtitle: Text(
                    'Rimuove definitivamente tutte le attività, anche quelle nel cestino ($_numeroAttivita)',
                  ),
                  value: deleteActivities,
                  onChanged: (v) =>
                      setModalState(() => deleteActivities = v ?? false),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Elimina categorie'),
                  subtitle: Text(
                    'Rimuove le categorie inserite e reinizializza ($_numeroCategorie)',
                  ),
                  value: deleteCategories,
                  onChanged: (v) =>
                      setModalState(() => deleteCategories = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Annulla'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: (!deleteActivities && !deleteCategories)
                  ? null
                  : () => Navigator.of(ctx).pop(true),
              child: const Text('Conferma reset'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true ||
        (!deleteActivities && !deleteCategories) ||
        !mounted)
      return;

    setState(() {
      _importing = true;
      _statusMessage = null;
    });

    try {
      await DatabaseHelper.instance.resetAndReinitDatabase(
        deleteActivities: deleteActivities,
        deleteCategories: deleteCategories,
      );
      if (deleteCategories) {
        await CategoryService.instance.resetAllCategoriesStorage();
      }
      await AlarmService.instance.syncAllAlarmsFromDb();
      final dopo = await _aggiornaConteggi();
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importedOk = true;
        _statusMessage =
            'Database reinizializzato • Attività: ${dopo.attivitaCount} • Categorie: ${dopo.categorieCount}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importedOk = false;
        _statusMessage = 'Errore durante il reset: $e';
      });
    }
  }
}
