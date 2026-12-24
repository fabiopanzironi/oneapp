import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/voice/voice_activity_parser.dart';
import '../../services/voice/voice_speech_speed.dart';
import '../../services/voice/voice_timing_settings.dart';
import 'offline_voice_dialog.dart';

const _wizardChannel = MethodChannel('ainapp/offline_voice_wizard');
const _blue = Color(0xFF1565C0);
const _red = Color(0xFFC62828);

Future<VoiceActivityDraft?> recordGuidedActivity(
  BuildContext context, {
  required DateTime reference,
  List<String> categories = const [],
  int speechSpeedPercent = VoiceSpeechSpeed.defaultPercent,
  VoiceTimingSettings timing = VoiceTimingSettings.defaults,
}) => showVoiceBottomSheet<VoiceActivityDraft>(
  context: context,
  builder: (_) => _GuidedVoiceDialog(
    reference: reference,
    categories: categories,
    speechSpeedPercent: speechSpeedPercent,
    timing: timing,
  ),
);

/// The native model is retained only across the questions and final summary.
Future<void> releaseGuidedVoiceModel() async {
  try {
    await _wizardChannel.invokeMethod<void>('releaseModel');
  } on PlatformException {
    // Android also releases it when the activity stops.
  } on MissingPluginException {}
}

class _GuidedVoiceDialog extends StatefulWidget {
  final DateTime reference;
  final List<String> categories;
  final int speechSpeedPercent;
  final VoiceTimingSettings timing;
  const _GuidedVoiceDialog({
    required this.reference,
    required this.categories,
    required this.speechSpeedPercent,
    required this.timing,
  });

  @override
  State<_GuidedVoiceDialog> createState() => _GuidedVoiceDialogState();
}

class _GuidedVoiceDialogState extends State<_GuidedVoiceDialog> {
  static const _prompts = [
    'Dimmi il titolo dell’attività.',
    'Per quando vuoi inserire l’attività?',
    'Ora dimmi l’orario.',
  ];
  static const _labels = ['Titolo', 'Data', 'Orario'];
  static const _examples = [
    'Campo da tennis',
    'Lunedì tra due settimane alle 10',
    '18:30 o sei e mezza di sera',
  ];
  final _answers = ['', '', ''];
  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  final _levels = List<double>.filled(16, 0, growable: true);
  int _step = 0;
  int _generation = 0;
  bool _busy = false;
  bool _closing = false;
  bool _interrupting = false;
  bool _listening = false;
  String _status = 'Preparazione voce…';
  String? _error;

  VoiceActivityDraft _draft({String? proposed}) {
    final values = [..._answers];
    if (proposed != null) {
      values[_step] = proposed;
      // Changing an answer must not reuse an old date/time from a later step.
      for (var i = _step + 1; i < values.length; i++) {
        values[i] = '';
      }
    }
    return VoiceActivityParser.guidedDraft(
      titleAnswer: values[0],
      dateAnswer: values[1],
      timeAnswer: values[2],
      now: widget.reference,
      categories: widget.categories,
    );
  }

  @override
  void initState() {
    super.initState();
    _wizardChannel.setMethodCallHandler((call) async {
      if (!mounted || !_busy || _closing || _interrupting) return;
      switch (call.method) {
        case 'speaking':
          setState(() {
            _listening = false;
            _status = 'Sto facendo la domanda…';
          });
          break;
        case 'listening':
          setState(() {
            _listening = true;
            _status = 'Sto ascoltando…';
            _levels.fillRange(0, _levels.length, 0);
          });
          break;
        case 'processing':
          setState(() {
            _listening = false;
            _status = 'Sto interpretando la risposta…';
          });
          break;
        case 'level':
          if (_listening && call.arguments is num) {
            setState(() {
              _levels.removeAt(0);
              _levels.add(
                (call.arguments as num).toDouble().clamp(0, 1).toDouble(),
              );
            });
          }
          break;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_closing) unawaited(_ask());
    });
  }

  String? _validate(String answer) {
    final draft = _draft(proposed: answer);
    if (_step == 0)
      return draft.title.isEmpty
          ? 'Indica un titolo, ad esempio campo da tennis.'
          : null;
    if (_step == 1)
      return draft.date == null
          ? 'Indica una data valida, ad esempio domani.'
          : null;
    if (draft.hour == null || draft.minute == null)
      return 'Indica un orario valido, ad esempio le nove e trenta.';
    if (!draft.complete)
      return 'L’orario è già trascorso. Scegli un orario futuro o cambia data.';
    return null;
  }

  void _accept(String answer) {
    final issue = _validate(answer);
    if (issue != null) {
      setState(() {
        _error = issue;
        _input.text = answer;
      });
      return;
    }
    _answers[_step] = answer.trim();
    for (var i = _step + 1; i < _answers.length; i++) {
      _answers[i] = '';
    }
    final result = _draft();
    // Data + valid time in answer 2: go directly to the shared review.
    if ((_step == 1 || _step == 2) && result.complete) {
      ++_generation;
      setState(() {
        _busy = false;
        _closing = true;
        _listening = false;
      });
      Navigator.of(context).pop(result);
      return;
    }
    setState(() {
      ++_step;
      _busy = false;
      _listening = false;
      _error = null;
      _input.clear();
      _status = 'Preparazione voce…';
    });
    unawaited(_ask());
  }

  void _submitManual(String answer) {
    if (!_busy && !_closing && !_interrupting) _accept(answer);
  }

  Future<void> _ask() async {
    if (!mounted || _busy || _closing || _interrupting) return;
    _inputFocus.unfocus();
    final generation = ++_generation;
    final step = _step;
    bool valid() =>
        mounted && !_closing && generation == _generation && step == _step;
    setState(() {
      _busy = true;
      _listening = false;
      _error = null;
      _status = 'Preparazione voce…';
    });
    try {
      for (var attempt = 0; attempt < 2; attempt++) {
        final response = await _wizardChannel.invokeMethod<String>('confirm', {
          'prompt': attempt == 0
              ? _prompts[step]
              : 'Non ho compreso. ${_prompts[step]}',
          'listen': true,
          'guided': true,
          'speechSpeedPercent': widget.speechSpeedPercent,
          ...widget.timing.channelArguments(guided: true),
        });
        if (!valid()) return;
        final lifecycle = WidgetsBinding.instance.lifecycleState;
        if (response == null ||
            (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
          setState(
            () => _status = 'Ascolto interrotto. Riprova o scrivi la risposta.',
          );
          return;
        }
        final issue = _validate(response);
        if (issue == null) {
          _accept(response);
          return;
        }
        setState(() {
          _listening = false;
          _error = issue;
          _input.text = response;
          _status = attempt == 0
              ? 'Riprovo…'
              : 'Scrivi la risposta o riprova a voce.';
        });
      }
    } on PlatformException catch (e) {
      if (valid())
        setState(() {
          _error = e.message ?? 'Voce offline non disponibile.';
          _status = 'Puoi continuare scrivendo.';
        });
    } on MissingPluginException {
      if (valid())
        setState(() {
          _error = 'Voce offline non disponibile.';
          _status = 'Puoi continuare scrivendo.';
        });
    } finally {
      if (valid())
        setState(() {
          _busy = false;
          _listening = false;
        });
    }
  }

  Future<void> _interrupt() async {
    if (!_busy || _closing || _interrupting) return;
    ++_generation;
    setState(() {
      _interrupting = true;
      _listening = false;
      _status = 'Interruzione in corso…';
    });
    try {
      await _wizardChannel.invokeMethod<void>('cancel');
    } on PlatformException {
      // The cancelled answer is invalidated even if the native call fails.
    } on MissingPluginException {}
    if (!mounted || _closing) return;
    setState(() {
      _busy = false;
      _interrupting = false;
      _status = 'Scrivi la risposta o riprova a voce.';
    });
    _inputFocus.requestFocus();
  }

  Future<void> _close() async {
    if (_closing || !mounted) return;
    ++_generation;
    final wasBusy = _busy;
    setState(() {
      _closing = true;
      _listening = false;
    });
    if (wasBusy) {
      try {
        await _wizardChannel.invokeMethod<void>('cancel');
      } on PlatformException {
      } on MissingPluginException {}
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _back() {
    if (_step == 0 || _busy || _closing || _interrupting) return;
    setState(() {
      --_step;
      _input.text = _answers[_step];
      _error = null;
      _status = 'Modifica la risposta o riprova a voce.';
    });
  }

  @override
  void dispose() {
    ++_generation;
    _wizardChannel.setMethodCallHandler(null);
    if (_busy && !_closing) {
      unawaited(
        _wizardChannel.invokeMethod<void>('cancel').catchError((Object _) {}),
      );
    }
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft();
    final date = draft.date;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_close());
      },
      child: VoiceSheet(
        title: 'Nuova attività · ${_step + 1}/3',
        onClose: _closing ? null : _close,
        children: [
          Row(
            children: List.generate(
              3,
              (i) => Expanded(
                child: Container(
                  height: 5,
                  margin: EdgeInsets.only(right: i == 2 ? 0 : 6),
                  decoration: BoxDecoration(
                    color: i <= _step ? _blue : const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_step > 0) ...[
            Text(
              draft.title,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF334155),
              ),
            ),
            if (_step > 1 && date != null)
              Text(
                '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
                style: const TextStyle(color: Color(0xFF64748B)),
              ),
            const SizedBox(height: 14),
          ],
          Text(
            _prompts[_step],
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: Color(0xFF182B47),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: CircleAvatar(
              radius: 34,
              backgroundColor: _listening
                  ? const Color(0xFFFFEEEE)
                  : const Color(0xFFE3F2FD),
              child: Icon(
                _listening ? Icons.mic : Icons.record_voice_over,
                color: _listening ? _red : _blue,
                size: 33,
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_listening)
            SizedBox(
              height: 44,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final level in _levels)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 80),
                        width: 4,
                        height: 4 + 36 * level,
                        decoration: BoxDecoration(
                          color: _blue,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Text(
            _status,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (_listening)
            Text(
              '${VoiceTimingSettings.secondsText(widget.timing.initialSeconds)} per iniziare · ${VoiceTimingSettings.secondsText(widget.timing.guidedPauseSeconds)} di silenzio per terminare',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _red),
            ),
          ],
          const SizedBox(height: 16),
          if (!_busy) ...[
            TextField(
              controller: _input,
              focusNode: _inputFocus,
              onSubmitted: _submitManual,
              decoration: InputDecoration(
                labelText: _labels[_step],
                hintText: _examples[_step],
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _closing ? null : () => _submitManual(_input.text),
              child: const Text('Continua'),
            ),
            TextButton.icon(
              onPressed: _closing ? null : _ask,
              icon: const Icon(Icons.mic_none),
              label: const Text('Riprova a voce'),
            ),
            if (_step > 0)
              TextButton(onPressed: _back, child: const Text('Indietro')),
          ] else
            OutlinedButton.icon(
              onPressed: _closing || _interrupting ? null : _interrupt,
              icon: const Icon(Icons.keyboard_outlined),
              label: const Text('Scrivi risposta'),
            ),
          TextButton(
            onPressed: _closing ? null : _close,
            child: const Text('Annulla'),
          ),
        ],
      ),
    );
  }
}
