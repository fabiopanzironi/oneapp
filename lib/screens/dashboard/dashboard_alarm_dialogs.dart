part of 'dashboard_screen.dart';

mixin _DashboardAlarmDialogs on _DashboardStateBase {
  @override
  Future<void> _apriImpostazioni() async {
    final section = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Impostazioni'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.alarm, color: kAppPrimary),
              title: const Text('Sveglie e avvisi'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(ctx, 'alarms'),
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.mic_none, color: kAppPrimary),
              title: const Text('Impostazioni vocali'),
              subtitle: const Text('Guida, voce e tempi di ascolto'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(ctx, 'voice'),
            ),
            const Divider(),
            ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.tune, color: kAppPrimary), title: const Text('Funzionalità'), subtitle: const Text('Visibilità e ordine delle sezioni'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.pop(ctx, 'features')), 
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Chiudi'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (section == 'alarms') await _apriDialogImpostazioniAvvisi();
    if (section == 'voice') await _apriImpostazioniVocali();
    if (section == 'features') await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FeaturesScreen()));
  }

  Future<void> _apriImpostazioniVocali() async {
    try {
      var mode = await VoiceInputSettings.getMode();
      var speed = await VoiceInputSettings.getSpeechSpeed();
      var timing = await VoiceInputSettings.getTiming();
      if (!mounted) return;
      final selected = await showDialog<(VoiceInputMode, int, VoiceTimingSettings)>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) => AlertDialog(
            title: const Text('Inserimento vocale'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RadioListTile<VoiceInputMode>(
                    contentPadding: EdgeInsets.zero,
                    value: VoiceInputMode.guided,
                    groupValue: mode,
                    onChanged: (v) {
                      if (v != null) update(() => mode = v);
                    },
                    title: const Text('Inserimento guidato'),
                    subtitle: const Text(
                      'Titolo, data e orario con domande vocali.',
                    ),
                  ),
                  RadioListTile<VoiceInputMode>(
                    contentPadding: EdgeInsets.zero,
                    value: VoiceInputMode.free,
                    groupValue: mode,
                    onChanged: (v) {
                      if (v != null) update(() => mode = v);
                    },
                    title: const Text('Inserimento libero'),
                    subtitle: Text(
                      'Un solo vocale. Termina dopo ${VoiceTimingSettings.secondsText(timing.freePauseSeconds)} di silenzio.',
                    ),
                  ),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'Velocità della voce',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        '$speed%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: kAppPrimary,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    key: const ValueKey('voice-speed-settings'),
                    value: speed.toDouble(),
                    min: VoiceSpeechSpeed.minPercent.toDouble(),
                    max: VoiceSpeechSpeed.maxPercent.toDouble(),
                    divisions:
                        (VoiceSpeechSpeed.maxPercent -
                            VoiceSpeechSpeed.minPercent) ~/
                        VoiceSpeechSpeed.stepPercent,
                    label: '$speed%',
                    onChanged: (value) => update(
                      () => speed = VoiceSpeechSpeed.normalize(value.round()),
                    ),
                  ),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [Text('Lenta'), Text('Veloce')],
                  ),
                  TextButton(
                    onPressed: () =>
                        update(() => speed = VoiceSpeechSpeed.defaultPercent),
                    child: const Text('Ripristina velocità normale'),
                  ),
                  const Divider(),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Tempi di ascolto',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  _voiceTimeSlider(
                    key: const ValueKey('voice-initial-wait'),
                    title: 'Attesa prima di parlare',
                    description: 'Tempo per iniziare a rispondere.',
                    value: timing.initialSeconds,
                    min: VoiceTimingSettings.minInitial,
                    max: VoiceTimingSettings.maxInitial,
                    onChanged: (v) => update(
                      () => timing = timing.copyWith(initialSeconds: v),
                    ),
                  ),
                  _voiceTimeSlider(
                    key: const ValueKey('voice-guided-pause'),
                    title: 'Pausa dopo la risposta guidata',
                    description: 'Vale anche per la conferma sì/no.',
                    value: timing.guidedPauseSeconds,
                    min: VoiceTimingSettings.minPause,
                    max: VoiceTimingSettings.maxPause,
                    onChanged: (v) => update(
                      () => timing = timing.copyWith(guidedPauseSeconds: v),
                    ),
                  ),
                  _voiceTimeSlider(
                    key: const ValueKey('voice-free-pause'),
                    title: 'Pausa dopo la dettatura libera',
                    description:
                        'Avvia l’interpretazione quando smetti di parlare.',
                    value: timing.freePauseSeconds,
                    min: VoiceTimingSettings.minPause,
                    max: VoiceTimingSettings.maxPause,
                    onChanged: (v) => update(
                      () => timing = timing.copyWith(freePauseSeconds: v),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        update(() => timing = VoiceTimingSettings.defaults),
                    child: const Text('Ripristina tempi predefiniti'),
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
                onPressed: () => Navigator.pop(ctx, (mode, speed, timing)),
                child: const Text('Salva'),
              ),
            ],
          ),
        ),
      );
      if (selected == null || !mounted) return;
      await VoiceInputSettings.setTiming(selected.$3);
      await VoiceInputSettings.setSpeechSpeed(selected.$2);
      await VoiceInputSettings.setMode(selected.$1);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Impossibile salvare le impostazioni vocali: $e'),
          ),
        );
    }
  }

  Widget _voiceTimeSlider({
    required Key key,
    required String title,
    required String description,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(child: Text(title)),
          const SizedBox(width: 8),
          Text(
            '${value} s',
            style: const TextStyle(
              color: kAppPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
      Text(description, style: const TextStyle(fontSize: 12)),
      Slider(
        key: key,
        value: value.toDouble(),
        min: min.toDouble(),
        max: max.toDouble(),
        divisions: max - min,
        label: VoiceTimingSettings.secondsText(value),
        onChanged: (v) => onChanged(v.round()),
      ),
    ],
  );

  @override
  Future<void> _apriDialogImpostazioniAvvisi() async {
    bool ripetiScaduteTmp = _ripetiSveglieScadute;
    bool allertaMultiplaTmp = _allertaMultiplaAvvio;
    final advance = await AdvanceNotificationSettings.load();
    var advanceEnabled = advance.enabled;
    var advanceMinutes = advance.minutes;

    final androidStatus = await AlarmService.instance.androidStatus();
    var showLockscreenDetails = true;
    try {
      showLockscreenDetails = await AlarmService.instance.getAndroidLockscreenAlarmDetails();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossibile leggere la preferenza di privacy.')),
      );
      return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Impostazioni sveglie e avvisi',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Notifica anticipata'),
                  subtitle: const Text('Impostazione predefinita per le nuove attività.'),
                  value: advanceEnabled,
                  onChanged: (v) => setModalState(() => advanceEnabled = v),
                ),
                if (advanceEnabled)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Anticipo'),
                      Flexible(child: DropdownButton<int>(
                        isExpanded: true,
                        value: advanceMinutes,
                        items: anticipoOptions.map((o) =>
                          DropdownMenuItem(value: o.minuti, child: Text(o.label)),
                        ).toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => advanceMinutes = v);
                        },
                      )),
                    ],
                  ),
                const Divider(),
                if (AlarmService.instance.isAndroid) ...[
                  SwitchListTile(
                    key: const ValueKey('alarm-lockscreen-details'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Mostra dettagli a schermo bloccato'),
                    subtitle: const Text('Mostra titolo, categoria e scadenza senza sbloccare il telefono.'),
                    value: showLockscreenDetails,
                    onChanged: (v) => setModalState(() => showLockscreenDetails = v),
                  ),
                  const Divider(),
                  const Text(
                    'Notifiche: vibrazione. Sveglie: suoneria di sistema.',
                  ),
                  for (final entry in {
                    'notifications': 'Notifiche Android',
                    'exact': 'Sveglie e allarmi esatti',
                    'fullscreen': 'Avvisi a schermo intero',
                  }.entries)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        androidStatus[entry.key] == true
                            ? Icons.check_circle_outline
                            : Icons.warning_amber_rounded,
                      ),
                      title: Text(entry.value),
                      subtitle: Text(
                        androidStatus[entry.key] == true
                            ? 'Consentito'
                            : 'Da autorizzare',
                      ),
                      trailing: const Icon(Icons.settings),
                      onTap: () async {
                        Navigator.of(ctx).pop();
                        await AlarmService.instance.openAndroidSettings(
                          entry.key,
                        );
                      },
                    ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      androidStatus['ordinaryChannel'] == false ||
                              androidStatus['ordinaryVibration'] == false
                          ? Icons.warning_amber_rounded
                          : Icons.vibration,
                    ),
                    title: const Text('Notifiche di scadenza'),
                    subtitle: Text(
                      androidStatus['ordinaryChannel'] == false ||
                              androidStatus['ordinaryVibration'] == false
                          ? 'Attiva avvisi e vibrazione'
                          : 'Impostazioni del canale',
                    ),
                    trailing: const Icon(Icons.settings),
                    onTap: () async {
                      Navigator.of(ctx).pop();
                      await AlarmService.instance.openAndroidSettings(
                        'channels',
                      );
                    },
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text('Prova notifica e vibrazione'),
                    onPressed: () async {
                      try {
                        await AlarmService.instance.testAndroidNotification();
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                      } catch (e) {
                        if (!ctx.mounted) return;
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text('Notifica di prova non inviata: $e'),
                          ),
                        );
                      }
                    },
                  ),
                  if (androidStatus['alarmChannel'] == false)
                    TextButton(
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await AlarmService.instance.openAndroidSettings(
                          'alarmChannel',
                        );
                      },
                      child: const Text('Controlla il canale Sveglie attività'),
                    ),
                  TextButton(
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await AlarmService.instance.openAndroidSettings(
                        'battery',
                      );
                    },
                    child: const Text(
                      'Batteria: verifica le restrizioni di Ainapp',
                    ),
                  ),
                  const Divider(),
                ],
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ripeti sveglie scadute'),
                  subtitle: const Text(
                    'Riavvisa ogni giorno all\'orario previsto per le attività scadute',
                  ),
                  value: ripetiScaduteTmp,
                  onChanged: (v) => setModalState(() => ripetiScaduteTmp = v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Allerta sveglie multiple all\'avvio'),
                  subtitle: const Text(
                    'Mostra un avviso se ci sono più sveglie allo stesso orario oggi',
                  ),
                  value: allertaMultiplaTmp,
                  onChanged: (v) => setModalState(() => allertaMultiplaTmp = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  if (AlarmService.instance.isAndroid) {
                    await AlarmService.instance.setAndroidLockscreenAlarmDetails(showLockscreenDetails);
                  }
                  await AdvanceNotificationSettings(advanceEnabled, advanceMinutes).save();
                } catch (_) {
                  if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Impossibile salvare le impostazioni delle sveglie.')),
                  );
                  return;
                }
                await AlarmService.instance.setRipetiSveglieScadute(
                  ripetiScaduteTmp,
                );
                await AlarmService.instance.setAllertaMultiplaAvvio(
                  allertaMultiplaTmp,
                );
                if (!mounted) return;
                setState(() {
                  _ripetiSveglieScadute = ripetiScaduteTmp;
                  _allertaMultiplaAvvio = allertaMultiplaTmp;
                });
                if (ctx.mounted) Navigator.of(ctx).pop();
                await _loadData(checkStartupMultiAlarm: false);
              },
              child: const Text('Salva'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void _mostraToastEDialogSveglieMultiple(
    List<GruppoSveglieOrario> gruppiMultipli,
  ) {
    final primoGruppo = gruppiMultipli.first;
    final titoli = primoGruppo.scadenze.map((s) => s.titolo).join(' • ');

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.white,
          elevation: 8,
          duration: const Duration(seconds: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: _rossoScadutaBordo, width: 1.5),
          ),
          content: Row(
            children: [
              const Icon(
                Icons.notifications_active,
                color: _rossoScadutaBordo,
                size: 26,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${primoGruppo.count} sveglie per oggi alle ${primoGruppo.ora}',
                      style: const TextStyle(
                        color: _rossoScadutaBordo,
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                    Text(
                      titoli,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.black87,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          action: SnackBarAction(
            label: 'Dettagli',
            textColor: _rossoScadutaBordo,
            onPressed: () =>
                _apriDialogDettaglioSveglieMultiple(gruppiMultipli),
          ),
        ),
      );

    _apriDialogDettaglioSveglieMultiple(gruppiMultipli);
  }

  @override
  Future<void> _apriDialogDettaglioSveglieMultiple(
    List<GruppoSveglieOrario> gruppi,
  ) async {
    final primo = gruppi.first;
    final tuttiItems = gruppi.expand((g) => g.scadenze).toList();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: _rosaScadutaSfondo,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.notifications_active,
                color: _rossoScadutaBordo,
                size: 32,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              gruppi.length == 1
                  ? '${primo.count} sveglie per oggi alle ${primo.ora}'
                  : '${tuttiItems.length} sveglie attive oggi',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _rossoScadutaBordo,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Attività con sveglia programmata o scaduta da evadere:',
                style: TextStyle(fontSize: 13, color: Colors.black87),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 250),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: tuttiItems.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final s = tuttiItems[idx];
                    final scaduta = s.isScaduta;
                    final ritardo = s.giorniRitardo;
                    final sottotitolo = scaduta
                        ? 'Scaduta da $ritardo ${ritardo == 1 ? 'giorno' : 'giorni'} • Sveglia ore ${s.oraSveglia}'
                        : 'Scade oggi • Sveglia ore ${s.oraSveglia}';

                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _modificaScadenza(s);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: scaduta
                              ? _rosaScadutaSfondo
                              : const Color(0xFFE3F2FD),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: scaduta
                                ? _rossoScadutaBordo
                                : _bluNonScaduta,
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              scaduta
                                  ? Icons.warning_amber_rounded
                                  : Icons.alarm,
                              color: scaduta
                                  ? _rossoScadutaBordo
                                  : _bluNonScaduta,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.titolo,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    sottotitolo,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scaduta
                                          ? _rossoScadutaTesto
                                          : Colors.black87,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: Colors.black54,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Chiudi'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _bluNonScaduta),
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() {
                _filtroStato = FiltroStatoReminder.scadute;
                _mostraEseguite = false;
              });
            },
            child: const Text('Vai alle scadute'),
          ),
        ],
      ),
    );
  }
}
