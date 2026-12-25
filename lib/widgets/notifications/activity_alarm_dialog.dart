import 'package:flutter/material.dart';
import '../../app/app_colors.dart';

/// The native lock-screen stays private; this dialog is shown in unlocked Ainapp.
class ActivityAlarmDialog extends StatelessWidget {
  final List<Map<String, dynamic>> alarms;
  final Future<void> Function() onDismiss;
  const ActivityAlarmDialog({super.key, required this.alarms, required this.onDismiss});

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    titlePadding: const EdgeInsets.fromLTRB(21, 20, 21, 0),
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            SizedBox(
              width: 28, height: 28,
              child: Image.asset('assets/ainapp_header_logo.png', fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(Icons.change_history, color: kAppPrimary)),
            ),
            const SizedBox(width: 6),
            const Text('Ainapp', style: TextStyle(fontSize: 22,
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
            for (var i = 0; i < alarms.length; i++) ...[
              if (i > 0) const Divider(height: 30),
              _ActivityAlarmContent(alarm: alarms[i]),
            ],
          ],
        ),
      ),
    ),
    actionsPadding: const EdgeInsets.fromLTRB(21, 10, 21, 22),
    actions: [
      SizedBox(
        width: 340,
        child: _StopAlarmButton(onDismiss: onDismiss),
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
                    const CircleAvatar(radius: 20, backgroundColor: kAppAccentSoft,
                      child: Icon(Icons.alarm, color: kAppPrimary)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(time,
                      style: const TextStyle(fontSize: 36, color: kAppPrimary,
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
