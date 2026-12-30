part of 'nuova_scadenza_screen.dart';

mixin _NewActivityPersistence on _NewActivityStateBase {
  @override
  int _calcolaNumeroOccorrenze() {
    final opt = _occorrenzaOptions.firstWhere(
      (o) => o.id == _selectedOccorrenzaId,
      orElse: () => _occorrenzaOptions[3],
    );
    if (opt.numeroFisso != null) {
      return opt.numeroFisso!;
    }
    final mesiTot = opt.mesiOrizzonte ?? 6;
    final stepMesi = (mesiPerPeriodicita(_periodicita) ?? 1);
    final count = mesiTot ~/ stepMesi;
    return count < 1 ? 1 : count;
  }

  @override
  Future<void> _salva() async {
    if (_savingActivity || !_advanceLoaded) return;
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

    final monthlyRule = MonthlyWeekdayRecurrence.fromLabel(_periodicita);
    if (monthlyRule != null && !monthlyRule.matchesDate(_dataScadenza)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('La data non corrisponde a ${monthlyRule.label}. Modifica la data o la frequenza.'),
      ));
      return;
    }
    setState(() => _savingActivity = true);
    try {
      final canSave = await confirmAndroidAlertPermissions(context, needsAlarm: _svegliaAttiva);
      if (!mounted || !canSave) return;
      String categoriaFinale = (_categoria ?? '').trim();
      if (categoriaFinale.isEmpty) {
        if (_categorie.isNotEmpty) {
          categoriaFinale = _categorie.first.trim();
        } else {
          categoriaFinale = 'Altro';
        }
      }

      // If the category list is empty, the normal fallback "Altro" must
      // actually be registered before saving the confirmed activity.
      if (_categorie.isEmpty && categoriaFinale == 'Altro') {
        await CategoryService.instance.addCategory(categoriaFinale);
      }
      if (!mounted) return;
      // Apply the same automatic suggestion on manual insertion too. Check
      // again after the asynchronous reads to respect any manual choice.
      if (!_iconaPersonalizzataUtente) {
        final systemImages = await _loadSystemActivityImages();
        final categoryImage = await CategoryService.instance.getCategoryIcon(categoriaFinale);
        if (!mounted) return;
        if (!_iconaPersonalizzataUtente) {
          final suggested = ActivityImageSelector.choose(
            title: _titoloCtrl.text,
            category: categoriaFinale,
            categoryImage: categoryImage,
            currentImage: _imagePath,
            systemImages: systemImages,
          );
          if (suggested != _imagePath) setState(() => _imagePath = suggested);
        }
      }
      final importo = parseAttivitaImporto(_importoCtrl.text);
      final notePulite = _noteCtrl.text.trim();
      final isRicorrente = _periodicita != 'Una tantum';
      final count = isRicorrente ? _calcolaNumeroOccorrenze() : 1;
      final serieId = isRicorrente ? 'serie_${DateTime.now().millisecondsSinceEpoch}' : null;

      final primaData = DateTime(
        _dataScadenza.year,
        _dataScadenza.month,
        _dataScadenza.day,
        _oraSveglia.hour,
        _oraSveglia.minute,
      );

      final activities = <Scadenza>[];
      final allegati = AllegatoAttivitaHelper.encodeAllegati(_allegatiPaths);
      for (int i = 0; i < count; i++) {
        final dt = aggiungiPeriodo(primaData, _periodicita, i);
        final s = Scadenza(
          titolo: _titoloCtrl.text.trim(),
          categoria: categoriaFinale,
          importo: importo,
          riferimento: _referenceCtrl.text.trim().isEmpty ? null : _referenceCtrl.text.trim(),
          isEntrata: _isEntrata,
          periodicita: _periodicita,
          dataScadenza: dt,
          svegliaAnticipoAttiva: _svegliaAnticipoAttiva,
          minutiAnticipoSveglia: _minutiAnticipoSveglia,
          svegliaAttiva: _svegliaAttiva,
          oraSveglia: formatAttivitaTime(_oraSveglia),
          eseguita: false,
          attiva: true,
          serieId: serieId,
          synced: false,
          imagePath: _imagePath,
          allegatoPath: allegati,
          note: notePulite.isEmpty ? null : notePulite,
          mapsLocation: _mapsCtrl.text.trim().isEmpty ? null : _mapsCtrl.text.trim(),
        );
        activities.add(s);
      }
      final ids = await DatabaseHelper.instance.insertScadenze(activities);
      String? notificationWarning;
      try {
        await AdvanceNotificationSettings(
          _svegliaAnticipoAttiva, _minutiAnticipoSveglia,
        ).save();
      } catch (_) {
        notificationWarning = ' Non è stato possibile memorizzare il preavviso predefinito.';
      }
      try {
        if (AlarmService.instance.isAndroid) {
          await AlarmService.instance.syncAllAlarmsFromDb();
        } else {
          for (var i = 0; i < activities.length; i++) {
            await AlarmService.instance.scheduleAlarmForScadenza(activities[i].copyWith(id: ids[i]));
          }
        }
      } catch (_) {
        notificationWarning = (notificationWarning ?? '') + ' Non è stato possibile aggiornare gli avvisi.';
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((count == 1 ? 'Attività inserita correttamente.' :
          '$count attività inserite correttamente.') + (notificationWarning ?? '')),
      ));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Errore durante il salvataggio: $e')),
      );
    } finally {
      if (mounted) setState(() => _savingActivity = false);
    }
  }
}
