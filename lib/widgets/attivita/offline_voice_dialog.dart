import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/voice/voice_timing_settings.dart';
import '../../services/voice/voice_input_settings.dart';

const _voiceBlue = Color(0xFF1565C0);
const _voiceRed = Color(0xFFC62828);

/// Shared modal route for both the microphone and the review. No accidental
/// swipe/tap outside can discard a transcript or confirm an activity.
Future<T?> showVoiceBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag: false,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
  ),
  clipBehavior: Clip.antiAlias,
  builder: builder,
);

/// Bottom sheet layout shared by both steps; scrolls on small screens and
/// when the keyboard opens to correct a transcript.
class VoiceSheet extends StatelessWidget {
  final String title;
  final VoidCallback? onClose;
  final List<Widget> children;
  const VoiceSheet({
    super.key,
    required this.title,
    required this.onClose,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => AnimatedPadding(
    duration: const Duration(milliseconds: 150),
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .92,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC8CFD8),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF182B47),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Chiudi',
                    onPressed: onClose,
                    icon: const Icon(Icons.close, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...children,
            ],
          ),
        ),
      ),
    ),
  );
}

/// The Android implementation runs Vosk exclusively on the device.
Future<String?> recordOfflineActivity(
  BuildContext context, {
  VoiceTimingSettings timing = VoiceTimingSettings.defaults,
}) => showVoiceBottomSheet<String>(
  context: context,
  builder: (_) => _OfflineVoiceDialog(timing: timing),
);

/// Notes never go through the activity parser. The existing offline engine
/// speaks the instruction before opening the microphone.
Future<String?> recordOfflineNotes(BuildContext context) async {
  final timing = await VoiceInputSettings.getTiming();
  final speed = await VoiceInputSettings.getSpeechSpeed();
  if (!context.mounted) return null;
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _OfflineVoiceDialog(
      timing: timing.copyWith(freePauseSeconds: 3),
      notesMode: true,
      speechSpeedPercent: speed,
    ),
  );
}

/// Preserve pauses between dictated tasks. Notes and guided activities remain unchanged.
Future<String?> recordOfflineTasklist(BuildContext context) async {
  final timing = await VoiceInputSettings.getTiming();
  final speed = await VoiceInputSettings.getSpeechSpeed();
  if (!context.mounted) return null;
  return showDialog<String>(context: context, barrierDismissible: false,
    builder: (_) => _OfflineVoiceDialog(timing: timing.copyWith(freePauseSeconds: 3), notesMode: true, tasklistMode: true, speechSpeedPercent: speed));
}

class _OfflineVoiceDialog extends StatefulWidget {
  final VoiceTimingSettings timing;
  final bool notesMode;
  final bool tasklistMode;
  final int speechSpeedPercent;
  const _OfflineVoiceDialog({required this.timing, this.notesMode = false, this.tasklistMode = false, this.speechSpeedPercent = 100});
  @override
  State<_OfflineVoiceDialog> createState() => _OfflineVoiceDialogState();
}

class _OfflineVoiceDialogState extends State<_OfflineVoiceDialog> {
  static const _channel = MethodChannel('ainapp/offline_voice');
  final _watch = Stopwatch();
  final _levels = List<double>.filled(20, 0, growable: true);
  Timer? _timer;
  bool _listening = false;
  bool _stopping = false;
  bool _finished = false;
  bool _closing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _channel.setMethodCallHandler((call) async {
      if (!mounted || _closing || _stopping || _finished) return;
      if (call.method == 'listening' && !_listening) {
        _watch.start();
        _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
          if (mounted && !_closing) setState(() {});
        });
        setState(() => _listening = true);
      } else if (call.method == 'processing') {
        _stopClock();
        setState(() => _stopping = true);
      } else if (call.method == 'level' &&
          _listening &&
          call.arguments is num) {
        final level = (call.arguments as num)
            .toDouble()
            .clamp(0.0, 1.0)
            .toDouble();
        setState(() {
          _levels.removeAt(0);
          _levels.add(level);
        });
      }
    });
    unawaited(_record());
  }

  void _stopClock() {
    _watch.stop();
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _record() async {
    try {
      final result = await _channel.invokeMethod<String>(
        'start',
        <String, Object>{
          ...widget.timing.channelArguments(guided: false),
          if (widget.notesMode) 'prompt': widget.tasklistMode ? 'Registra le voci della tasklist' : 'Registra il messaggio',
          if (widget.tasklistMode) 'tasklistMode': true,
          if (widget.notesMode) 'speechSpeedPercent': widget.speechSpeedPercent,
        },
      );
      _finished = true;
      _stopClock();
      if (!mounted || _closing) return;
      if (result == null || result.trim().isEmpty) {
        setState(() {
          _listening = false;
          _error = 'Nessun testo riconosciuto. Riprova parlando chiaramente.';
        });
      } else {
        Navigator.of(context).pop(result.trim());
      }
    } on PlatformException catch (e) {
      _finished = true;
      _stopClock();
      if (mounted && !_closing)
        setState(() {
          _listening = false;
          _error = e.message ?? 'Riconoscimento offline non disponibile.';
        });
    } on MissingPluginException {
      _finished = true;
      _stopClock();
      if (mounted && !_closing)
        setState(() {
          _listening = false;
          _error = 'Funzione non disponibile su questo dispositivo.';
        });
    }
  }

  Future<void> _stop() async {
    if (_stopping || _closing || !_listening) return;
    _stopClock();
    setState(() => _stopping = true);
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException {
      if (mounted && !_closing)
        setState(() {
          _error = 'Non è stato possibile terminare la registrazione.';
        });
    }
  }

  Future<void> _cancel() async {
    if (_closing) return;
    setState(() => _closing = true);
    _stopClock();
    // Native cancel waits for the microphone and model to be released, so a
    // new recording can be started immediately after the sheet is closed.
    if (!_finished) {
      try {
        await _channel.invokeMethod<void>('cancel');
      } on PlatformException {
        // Closing must remain possible if Android has already ended the session.
      } on MissingPluginException {
        // Unsupported platform; nothing to release.
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _stopClock();
    _channel.setMethodCallHandler(null);
    if (!_finished && !_closing) {
      unawaited(
        _channel.invokeMethod<void>('cancel').catchError((Object _) {}),
      );
    }
    super.dispose();
  }

  String get _elapsed {
    final seconds = _watch.elapsed.inSeconds.clamp(0, 45).toInt();
    return '00:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final active = _listening && !_stopping && !_closing && _error == null;
    final title = _error != null
        ? 'Dettatura non riuscita'
        : _closing
        ? 'Chiusura in corso…'
        : _stopping
        ? 'Interpretazione in corso…'
        : _listening
        ? 'Sto ascoltando…'
        : 'Preparazione microfono…';
    if (widget.notesMode) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) unawaited(_cancel());
        },
        child: AlertDialog(
          backgroundColor: Colors.white,
          title: Text(widget.tasklistMode ? 'Registra le voci della tasklist' : 'Registra il messaggio', textAlign: TextAlign.center),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(radius: 36, backgroundColor: const Color(0xFFE3F2FD),
                  child: Icon(Icons.mic_none, size: 34, color: _voiceBlue)),
                const SizedBox(height: 16),
                if (active)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final level in _levels.take(12))
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 95),
                            width: 4, height: 6 + 30 * level,
                            decoration: BoxDecoration(color: _voiceBlue,
                              borderRadius: BorderRadius.circular(3)),
                          ),
                        ),
                    ],
                  )
                else if (_error == null)
                  const LinearProgressIndicator(),
                const SizedBox(height: 12),
                Text(_error ?? (_stopping ? 'Interpretazione in corso…' :
                    _listening ? 'Ascolto in corso…' : 'Preparazione microfono…'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                if (_error == null)
                  const Text('La dettatura termina dopo 3 secondi di silenzio.',
                    textAlign: TextAlign.center),
              ],
            ),
          ),
          actions: [
            if (active) TextButton(onPressed: _stop, child: const Text('Termina')),
            TextButton(onPressed: _closing ? null : _cancel,
              child: Text(_error == null ? 'Annulla' : 'Chiudi')),
          ],
        ),
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_cancel());
      },
      child: VoiceSheet(
        title: title,
        onClose: _closing ? null : _cancel,
        children: [
          if (_error != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(_error!, textAlign: TextAlign.center),
            ),
          ] else ...[
            Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: active
                      ? const Color(0xFFFFEEEE)
                      : const Color(0xFFE3F2FD),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.mic_none,
                  size: 40,
                  color: active ? _voiceRed : _voiceBlue,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _elapsed,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: Color(0xFF364356),
              ),
            ),
            if (active)
              ExcludeSemantics(
                child: SizedBox(
                  height: 64,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final level in _levels)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 95),
                            width: 4,
                            height: 5 + 48 * level,
                            decoration: BoxDecoration(
                              color: _voiceBlue,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              )
            else ...[
              const SizedBox(height: 26),
              const LinearProgressIndicator(),
              const SizedBox(height: 26),
            ],
            Text(
              _stopping
                  ? 'Sto interpretando il testo riconosciuto.'
                  : 'Parla ora. Hai ${VoiceTimingSettings.secondsText(widget.timing.initialSeconds)} per iniziare. La registrazione termina dopo ${VoiceTimingSettings.secondsText(widget.timing.freePauseSeconds)} di silenzio.\nEs. “Pagare la bolletta domani alle nove e trenta, 75 euro, con sveglia e preavviso di un’ora”.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF5A6675),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Riconoscimento offline · max 45 sec.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Color(0xFF667789)),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: active ? _stop : null,
              style: FilledButton.styleFrom(
                backgroundColor: _voiceRed,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.stop, size: 19),
              label: const Text(
                'Termina registrazione',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
          const SizedBox(height: 6),
          TextButton(
            onPressed: _closing ? null : _cancel,
            child: Text(_error == null ? 'Annulla' : 'Chiudi'),
          ),
        ],
      ),
    );
  }
}
