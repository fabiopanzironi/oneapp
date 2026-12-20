import 'package:flutter/material.dart';
import '../../app/app_colors.dart';
import '../../models/attivita_form_options.dart';
import '../../utils/attivita_form_utils.dart';
import 'attivita_accordion.dart';

class AttivitaAlarmSection extends StatelessWidget {
  final bool isOpen, advanceEnabled, alarmEnabled;
  final int advanceMinutes;
  final String periodicity;
  final TimeOfDay alarmTime;
  final List<Widget> extraOptions;
  final VoidCallback onToggle;
  final ValueChanged<String> onPeriodicityChanged;
  final ValueChanged<bool> onAdvanceChanged, onAlarmChanged;
  final ValueChanged<int> onAdvanceMinutesChanged;
  final ValueChanged<TimeOfDay> onTimeChanged;

  const AttivitaAlarmSection({
    super.key,
    required this.isOpen, required this.onToggle,
    required this.periodicity, required this.onPeriodicityChanged,
    required this.advanceEnabled, required this.onAdvanceChanged,
    required this.advanceMinutes, required this.onAdvanceMinutesChanged,
    required this.alarmEnabled, required this.onAlarmChanged,
    required this.alarmTime, required this.onTimeChanged,
    this.extraOptions = const [],
  });

  @override
  Widget build(BuildContext context) => AttivitaAccordion(
              icon: Icons.notifications_none,
              title: 'Allarmi e frequenze',
              isOpen: isOpen,
              onToggle: onToggle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: periodicitaAttivita.map((per) {
                      final sel = periodicity == per;
                      return ChoiceChip(
                        label: Text(per),
                        selected: sel,
                        selectedColor: kAppPrimary,
                        labelStyle: TextStyle(color: sel ? Colors.white : Colors.black87),
                        onSelected: (_) => onPeriodicityChanged(per),
                      );
                    }).toList(),
                  ),
                  ...extraOptions,
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Promemoria anticipato'),
                    activeThumbColor: kAppPrimary,
                    value: advanceEnabled,
                    onChanged: onAdvanceChanged,
                  ),
                  if (advanceEnabled)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Anticipo'),
                        DropdownButton<int>(
                          value: advanceMinutes,
                          items: anticipoOptions
                              .map((o) => DropdownMenuItem(value: o.minuti, child: Text(o.label)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) onAdvanceMinutesChanged(v);
                          },
                        ),
                      ],
                    ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Sveglia alla scadenza'),
                    activeThumbColor: kAppPrimary,
                    value: alarmEnabled,
                    onChanged: onAlarmChanged,
                  ),
                  if (alarmEnabled || advanceEnabled)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.alarm, color: kAppPrimary),
                      title: const Text('Orario sveglia'),
                      subtitle: Text(formatAttivitaTime(alarmTime)),
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: alarmTime,
                        );
                        if (picked != null && context.mounted) onTimeChanged(picked);
                      },
                    ),
                ],
              ),
            );
}
