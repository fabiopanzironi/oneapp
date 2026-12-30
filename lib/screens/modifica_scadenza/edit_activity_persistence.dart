part of 'modifica_scadenza_screen.dart';

mixin _EditActivityPersistence on _EditActivityStateBase {
  @override
  Scadenza _costruisciScadenzaAggiornata() {
    final importo = parseAttivitaImporto(_importoCtrl.text);
    final notePulite = _noteCtrl.text.trim();
    final dataConOra = DateTime(
      _dataScadenza.year,
      _dataScadenza.month,
      _dataScadenza.day,
      _oraSveglia.hour,
      _oraSveglia.minute,
    );

    return widget.scadenza.copyWith(
      titolo: _titoloCtrl.text.trim().isEmpty
          ? widget.scadenza.titolo
          : _titoloCtrl.text.trim(),
      categoria: _categoria.trim().isEmpty
          ? widget.scadenza.categoria
          : _categoria.trim(),
      importo: importo,
      riferimento: _referenceCtrl.text.trim(),
      clearRiferimento: _referenceCtrl.text.trim().isEmpty,
      clearImporto: importo == null,
      importoPagato: importo == null ? null : _paidAmount,
      dataPagamento: importo == null ? null : _paidDate,
      clearPagamento: importo == null || _paidAmount == null || _paidDate == null,
      isEntrata: _isEntrata,
      periodicita: _periodicita,
      dataScadenza: dataConOra,
      svegliaAnticipoAttiva: _svegliaAnticipoAttiva,
      minutiAnticipoSveglia: _minutiAnticipoSveglia,
      svegliaAttiva: _svegliaAttiva,
      oraSveglia: formatAttivitaTime(_oraSveglia),
      eseguita: _eseguita,
      attiva: _attiva,
      synced: false,
      imagePath: _imagePath,
      clearImage: _imagePath == null,
      allegatoPath: AllegatoAttivitaHelper.encodeAllegati(_allegatiPaths),
      clearAllegato: _allegatiPaths.isEmpty,
      note: notePulite.isEmpty ? null : notePulite,
      clearNote: notePulite.isEmpty,
      mapsLocation: _mapsCtrl.text.trim(),
      clearMapsLocation: _mapsCtrl.text.trim().isEmpty,
    );
  }

  @override
  Future<void> _salvaERientra(Scadenza aggiornata) async {
    if (_savingActivity || _voiceBusy) return;
    if (_importoCtrl.text.trim().isNotEmpty && parseAttivitaImporto(_importoCtrl.text)==null) {
      setState(()=>_importoAperto=true);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Inserisci un importo valido.')));
      return;
    }
    final mapsError = ActivityMaps.validate(_mapsCtrl.text);
    if (mapsError != null) {
      setState(() => _mapsOpen = true);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mapsError)));
      return;
    }
    setState(()=>_savingActivity = true);
    try {
      if (aggiornata.attiva && !aggiornata.eseguita) {
        final canSave = await confirmAndroidAlertPermissions(
          context,
          needsAlarm: aggiornata.svegliaAttiva,
        );
        if (!mounted || !canSave) return;
      }
      final db = DatabaseHelper.instance;
      final precedente = aggiornata.id == null
          ? null
          : await db.getScadenzaById(aggiornata.id!);
      final aggiornate = await db.updateScadenza(aggiornata);
      if (aggiornate == 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Attività non più disponibile. Controlla il cestino.',
              ),
            ),
          );
          Navigator.of(context).pop(true);
        }
        return;
      }
      if (_advanceChanged) {
        try {
          await AdvanceNotificationSettings(
            aggiornata.svegliaAnticipoAttiva, aggiornata.minutiAnticipoSveglia,
          ).save();
        } catch (_) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Preferenza di preavviso non memorizzata.')),
          );
        }
      }
      await AlarmService.instance.scheduleAlarmForScadenza(aggiornata);
      if (!mounted) return;
      if (aggiornate > 0 &&
          precedente != null &&
          !precedente.eseguita &&
          aggiornata.eseguita) {
        try {
          final completate = (await db.getAllScadenze())
              .where((s) => s.eseguita)
              .length;
          if (!mounted) return;
          final mostra = await RegistrationService.instance
              .claimRegistrationInvitation(completate);
          if (!mounted) return;
          if (mostra) {
            final registrato = await showRegistrationUnlockDialog(
              context,
              milestone: true,
            );
            if (!mounted) return;
            if (registrato) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Registrazione completata. Account Ainapp attivo!',
                  ),
                ),
              );
            }
          }
        } catch (e) {
          debugPrint('Errore invito registrazione: $e');
        }
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Salvataggio non riuscito: $e')));
    } finally {
      if(mounted) setState(()=>_savingActivity=false);
    }
  }

  @override
  Future<void> _toggleEseguitaERientra() async {
    if (_savingActivity) return;
    final nuovoStato = !_eseguita;
    await _salvaERientra(
      _costruisciScadenzaAggiornata().copyWith(
        eseguita: nuovoStato,
        synced: false,
      ),
    );
  }

  @override
  Future<void> _salva() async {
    if (_savingActivity || _voiceBusy) return;
    if (_importoCtrl.text.trim().isNotEmpty && parseAttivitaImporto(_importoCtrl.text)==null) {
      setState(()=>_importoAperto=true);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Inserisci un importo valido.')));
      return;
    }
    final mapsError = ActivityMaps.validate(_mapsCtrl.text);
    if (mapsError != null) {
      setState(() => _mapsOpen = true);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mapsError)));
      return;
    }
    if (!_formKey.currentState!.validate() || _titoloCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Inserisci un titolo per la scadenza.')),
      );
      return;
    }
    if (_categoria.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seleziona o crea una categoria.')),
      );
      return;
    }
    await _salvaERientra(_costruisciScadenzaAggiornata());
  }

  @override
  Future<void> _copiaAttivita() async {
    if (_voiceBusy || _savingActivity) return;
    if (_importoCtrl.text.trim().isNotEmpty && parseAttivitaImporto(_importoCtrl.text)==null) {
      setState(()=>_importoAperto=true);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Inserisci un importo valido.')));
      return;
    }
    final mapsError = ActivityMaps.validate(_mapsCtrl.text);
    if (mapsError != null) {
      setState(() => _mapsOpen = true);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mapsError)));
      return;
    }
    final origine = _costruisciScadenzaAggiornata().copyWith(
      allegatoPath: null,
      clearAllegato: true,
    );
    final copiada = await AttivitaActionsHelper.duplicaAttivitaConConferma(
      context,
      origine,
    );
    if (copiada != null && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Future<void> _elimina() async {
    if (widget.scadenza.id == null) return;
    final conferma = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sposta nel cestino'),
        content: Text(
          "Vuoi spostare l'attività \"${widget.scadenza.titolo}\" nel cestino? Potrai recuperarla in seguito.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annulla'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kAppDanger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sposta nel cestino'),
          ),
        ],
      ),
    );
    if (conferma != true) return;

    await DatabaseHelper.instance.deleteScadenza(widget.scadenza.id!);
    await AlarmService.instance.cancelAlarmForScadenza(widget.scadenza.id!);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }
}
