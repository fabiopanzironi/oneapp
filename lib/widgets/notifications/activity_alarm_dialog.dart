import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../app/app_colors.dart';

/// In-app version of the native alarm card; the same visual hierarchy is used on the lock screen.
class ActivityAlarmDialog extends StatefulWidget {
  final List<Map<String, dynamic>> alarms;
  final Future<void> Function(List<int> ids) onDismiss;
  final Future<List<Map<String, dynamic>>> Function()? refreshAlarms;
  const ActivityAlarmDialog({super.key, required this.alarms,
    required this.onDismiss, this.refreshAlarms});

  @override
  State<ActivityAlarmDialog> createState() => _ActivityAlarmDialogState();
}

class _ActivityAlarmDialogState extends State<ActivityAlarmDialog> {
  late List<Map<String, dynamic>> _alarms;
  Timer? _timer;
  bool _refreshing = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _alarms = widget.alarms;
    if (widget.refreshAlarms != null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
    }
  }

  Future<void> _refresh() async {
    if (_refreshing || _closing || !mounted) return;
    _refreshing = true;
    try {
      final current = await widget.refreshAlarms!();
      if (!mounted || _closing) return;
      if (current.isEmpty) {
        // The native lock-screen stop action may have cleared this alarm.
        // Never pop an unrelated route above this dialog.
        if (ModalRoute.of(context)?.isCurrent == true) {
          _closing = true;
          Navigator.of(context).pop();
        }
      } else if (jsonEncode(current) != jsonEncode(_alarms)) {
        setState(() => _alarms = current);
      }
    } catch (e) {
      debugPrint('Aggiornamento sveglie: $e');
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _dismissDisplayed() async {
    if (_closing) return;
    _closing = true;
    try {
      await widget.onDismiss(_alarms.map((a) => (a['id'] as num?)?.toInt())
          .whereType<int>().toList());
    } finally {
      if (mounted) _closing = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: Colors.white,
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    titlePadding: const EdgeInsets.fromLTRB(21, 20, 21, 0),
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            SizedBox(
              width: 46, height: 46,
              child: ClipRect(child: OverflowBox(
                minWidth: 80, maxWidth: 80, minHeight: 80, maxHeight: 80,
                child: Image.asset('assets/ainapp_header_logo.png', fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(Icons.change_history, color: kAppPrimary, size: 44)),
              )),
            ),
            const SizedBox(width: 6),
            const Text('Ainapp', style: TextStyle(fontSize: 25,
              color: kAppPrimary, fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 10),
        const Divider(height: 1),
      ],
    ),
    contentPadding: const EdgeInsets.fromLTRB(21, 13, 21, 20),
    content: SizedBox(
      width: 340,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < _alarms.length; i++) ...[
              if (i > 0) const Divider(height: 30),
              _ActivityAlarmContent(alarm: _alarms[i]),
            ],
          ],
        ),
      ),
    ),
    actionsPadding: const EdgeInsets.fromLTRB(21, 10, 21, 22),
    actions: [
      SizedBox(
        width: 340,
        child: _StopAlarmButton(onDismiss: _dismissDisplayed),
      ),
    ],
  );
}

class _ActivityAlarmContent extends StatelessWidget {
  final Map<String, dynamic> alarm;
  const _ActivityAlarmContent({required this.alarm});

  @override
  Widget build(BuildContext context) {
    final rawTitle = (alarm['title'] ?? '').toString().trim();
    final title = rawTitle.replaceFirst(RegExp(r'^(Sveglia|Scadenza):\s*', caseSensitive: false), '').trim();
    final lines = (alarm['body'] ?? '').toString().split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    String? category, date, time;
    final other = <String>[];
    for (final line in lines) {
      if (line.startsWith('Categoria:')) {
        category = line;
      } else if (line.startsWith('Scadenza:')) {
        date = line;
      } else if (RegExp(r'^Ore\s+\d{1,2}:\d{2}$', caseSensitive: false).hasMatch(line)) {
        time = line.replaceFirst(RegExp(r'^Ore\s+', caseSensitive: false), '');
      } else {
        other.add(line);
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title.isEmpty ? 'Attività' : title,
          style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, height: 1.15)),
        if (category != null) ...[
          const SizedBox(height: 5),
          Text(category, style: const TextStyle(fontSize: 14, color: Colors.black54)),
        ],
        const SizedBox(height: 16),
        if (time != null || date != null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFF3F6FB),
              borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (time != null)
                  Row(children: [
                    const CircleAvatar(radius: 33, backgroundColor: kAppAccentSoft,
                      child: Icon(Icons.alarm, color: kAppPrimary, size: 44)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(time,
                      style: const TextStyle(fontSize: 40, color: kAppPrimary,
                        fontWeight: FontWeight.w800))),
                  ]),
                if (date != null) Padding(
                  padding: EdgeInsets.only(top: time != null ? 12 : 0),
                  child: Text(date, style: const TextStyle(fontSize: 14, color: Colors.black54)),
                ),
              ],
            ),
          ),
        for (final line in other)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(line)),
      ],
    );
  }
}

class _StopAlarmButton extends StatefulWidget {
  final Future<void> Function() onDismiss;
  const _StopAlarmButton({required this.onDismiss});
  @override
  State<_StopAlarmButton> createState() => _StopAlarmButtonState();
}
class _StopAlarmButtonState extends State<_StopAlarmButton> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(backgroundColor: kAppPrimary, foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(52)),
    onPressed: _busy ? null : () async {
      setState(() => _busy = true);
      try {
        await widget.onDismiss();
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    },
    icon: const Icon(Icons.alarm),
    label: const Text('Interrompi sveglia', style: TextStyle(fontWeight: FontWeight.w700)),
  );
}
