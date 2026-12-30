part of 'settings_screen.dart';

mixin _AlarmSettingsPage on State<SettingsScreen> {
  Future<void> _apriDialogImpostazioniAvvisi() async {
    bool ripetiScaduteTmp = await AlarmService.instance.getRipetiSveglieScadute();
    bool allertaMultiplaTmp = await AlarmService.instance.getAllertaMultiplaAvvio();
    final advance = await AdvanceNotificationSettings.load();
    var advanceEnabled = advance.enabled;
    var advanceMinutes = advance.minutes;

    final androidStatus = await AlarmService.instance.androidStatus();
    var showLockscreenDetails = true;
    var duration = 3;
    var saving = false;
    try {
      showLockscreenDetails = await AlarmService.instance.getAndroidLockscreenAlarmDetails();
      duration = await AlarmService.instance.getDurationSeconds();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossibile leggere la preferenza di privacy.')),
      );
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SettingsEditorFrame(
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
                  Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Durata della sveglia',style:TextStyle(fontWeight:FontWeight.w700)),Text('$duration secondi')]),
                  Slider(min:3,max:30,divisions:27,value:duration.toDouble(),label:'$duration s',onChanged:(v)=>setModalState(()=>duration=v.round())),
                  const Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('3 s'),Text('30 s')]),
                  const Text('La suoneria si interrompe automaticamente.'),
                  const Divider(),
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
              onPressed: saving ? null : () async {
                setModalState(() => saving = true);
                try {
                  if (AlarmService.instance.isAndroid) {
                    await AlarmService.instance.setAndroidLockscreenAlarmDetails(showLockscreenDetails);
                    await AlarmService.instance.setDurationSeconds(duration);
                  }
                  await AdvanceNotificationSettings(advanceEnabled, advanceMinutes).save();
                  await acknowledgePermissionsPrompt();
                  await AlarmService.instance.setRipetiSveglieScadute(ripetiScaduteTmp);
                  await AlarmService.instance.setAllertaMultiplaAvvio(allertaMultiplaTmp);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } catch (_) {
                  if (ctx.mounted) {
                    setModalState(() => saving = false);
                    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Impossibile salvare le impostazioni delle sveglie.')));
                  }
                }
              },
              child: const Text('Conferma'),
            ),
          ],
        ),
      ),
    ));
  }
}
