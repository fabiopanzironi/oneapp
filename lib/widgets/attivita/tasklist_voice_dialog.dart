import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/tasklist.dart';
import '../../services/voice/voice_input_settings.dart';

typedef TasklistVoiceDraft = ({String title, List<String> items});

Future<TasklistVoiceDraft?> recordGuidedTasklist(BuildContext context) async {
  final speed = await VoiceInputSettings.getSpeechSpeed();
  if (!context.mounted) return null;
  return showDialog<TasklistVoiceDraft>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _TasklistVoiceDialog(speed: speed),
  );
}

class _TasklistVoiceDialog extends StatefulWidget {
  final int speed;
  const _TasklistVoiceDialog({required this.speed});
  @override
  State<_TasklistVoiceDialog> createState() => _TasklistVoiceDialogState();
}

class _TasklistVoiceDialogState extends State<_TasklistVoiceDialog> {
  static const _channel = MethodChannel('ainapp/offline_voice');
  static const _blue = Color(0xFF1565C0);
  static const _prompts = [
    'Dimmi il titolo della nuova tasklist.',
    'Scandisci ogni voce singolarmente, con una pausa di un secondo tra una voce e l’altra. Per terminare, di’ grazie o stop.',
  ];
  final _levels = List<double>.filled(12, 0);
  int _phase = 0;
  bool _listening = false;
  bool _closing = false;
  bool _running = false;
  bool _released = false;
  String _status = 'Preparazione microfono…';
  String _title = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _channel.setMethodCallHandler((call) async {
      if (!mounted || _closing || !_running) return;
      switch (call.method) {
        case 'speaking':
          setState(() { _listening = false; _status = 'Guida vocale…'; });
          break;
        case 'listening':
          setState(() {
            _listening = true;
            _status = 'Ascolto in corso…';
            _levels.fillRange(0, _levels.length, 0);
          });
          break;
        case 'processing':
          setState(() { _listening = false; _status = 'Interpretazione in corso…'; });
          break;
        case 'level':
          if (_listening && call.arguments is num) {
            setState(() {
              for (var i = 0; i < _levels.length - 1; i++) {
                _levels[i] = _levels[i + 1];
              }
              _levels.last = (call.arguments as num).toDouble().clamp(0, 1).toDouble();
            });
          }
          break;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_closing) unawaited(_run());
    });
  }

  /// Title and items run as distinct native recognition sessions. The second
  /// question starts even if the title session timed out with no speech.
  Future<String?> _listen(int phase) => _channel.invokeMethod<String>('start', {
    'prompt': _prompts[phase],
    'speechSpeedPercent': widget.speed,
    'initialSilenceMs': 3000,
    'trailingSilenceMs': 3000,
    'retainModel': true,
    'tasklistMode': phase == 1,
  });

  Future<void> _release() async {
    if (_released) return;
    _released = true;
    try { await _channel.invokeMethod<void>('releaseModel'); } catch (_) {}
  }

  Future<void> _run() async {
    if (_running || _closing) return;
    setState(() => _running = true);
    try {
      final title = await _listen(0);
      if (!mounted || _closing) return;
      final clean = (title ?? '').trim();
      _title = clean.isEmpty ? '' : clean[0].toUpperCase() + clean.substring(1);
      setState(() {
        _phase = 1;
        _listening = false;
        _status = 'Preparazione microfono…';
      });
      final transcript = await _listen(1);
      if (!mounted || _closing) return;
      final items = parseGuidedTasklistItems(transcript ?? '');
      await _release();
      if (!mounted || _closing) return;
      setState(() { _running = false; _closing = true; });
      Navigator.of(context).pop<TasklistVoiceDraft>((title: _title, items: items));
    } catch (e) {
      await _release();
      if (!mounted || _closing) return;
      setState(() {
        _running = false;
        _listening = false;
        _error = e is PlatformException
            ? (e.message ?? 'Riconoscimento offline non riuscito.')
            : 'Riconoscimento offline non disponibile.';
      });
    }
  }

  Future<void> _stop() async {
    if (!_listening || _closing) return;
    setState(() { _listening = false; _status = 'Interpretazione in corso…'; });
    try { await _channel.invokeMethod<void>('stop'); }
    catch (_) { if (mounted && !_closing) await _cancel(); }
  }

  Future<void> _cancel() async {
    if (_closing) return;
    setState(() { _closing = true; _listening = false; });
    if (_running) {
      try { await _channel.invokeMethod<void>('cancel'); } catch (_) {}
    }
    await _release();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _channel.setMethodCallHandler(null);
    if (_running && !_closing) {
      unawaited(_channel.invokeMethod<void>('cancel').catchError((Object _) {}));
    }
    unawaited(_release());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(_cancel());
    },
    child: AlertDialog(
      backgroundColor: Colors.white,
      title: Text(_phase == 0 ? 'Titolo della tasklist' : 'Voci della tasklist',
        textAlign: TextAlign.center),
      content: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_phase == 1 && _title.isNotEmpty) ...[
            Text(_title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
          ],
          const CircleAvatar(radius: 36, backgroundColor: Color(0xFFE3F2FD),
            child: Icon(Icons.mic_none, size: 34, color: _blue)),
          const SizedBox(height: 16),
          if (_listening)
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final level in _levels) Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: AnimatedContainer(duration: const Duration(milliseconds: 95),
                  width: 4, height: 6 + 30 * level,
                  decoration: BoxDecoration(color: _blue, borderRadius: BorderRadius.circular(3))),
              ),
            ])
          else if (_error == null) const LinearProgressIndicator(),
          const SizedBox(height: 12),
          Text(_error ?? _status, textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600)),
          if (_error == null) ...[
            const SizedBox(height: 8),
            Text(_prompts[_phase], textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(_phase == 0 ? 'Dopo 3 secondi di silenzio passerò alle voci.'
                : 'La dettatura termina dopo 3 secondi di silenzio.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54, fontSize: 13)),
          ],
        ],
      )),
      actions: [
        if (_listening) TextButton(onPressed: _stop,
          child: Text(_phase == 0 ? 'Continua' : 'Termina')),
        TextButton(onPressed: _closing ? null : _cancel,
          child: Text(_error == null ? 'Annulla' : 'Chiudi')),
      ],
    ),
  );
}
