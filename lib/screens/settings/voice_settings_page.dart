part of 'settings_screen.dart';

mixin _VoiceSettingsPage on State<SettingsScreen> {
  Future<void> _apriImpostazioniVocali() async {
    try {
      var mode = await VoiceInputSettings.getMode();
      var speed = await VoiceInputSettings.getSpeechSpeed();
      var timing = await VoiceInputSettings.getTiming();
      if (!mounted) return;
      final selected = await Navigator.of(context).push<(VoiceInputMode, int, VoiceTimingSettings)>(MaterialPageRoute(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) => SettingsEditorFrame(
            title: const Text('Impostazioni vocali'),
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
                child: const Text('Conferma'),
              ),
            ],
          ),
        ),
      ));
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

}
