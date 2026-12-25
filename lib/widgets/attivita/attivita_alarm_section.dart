import 'package:flutter/material.dart';
import '../../app/app_colors.dart';
import '../../models/attivita_form_options.dart';
import 'attivita_accordion.dart';

class AttivitaAlarmSection extends StatelessWidget {
  final bool isOpen, advanceEnabled, alarmEnabled;
  final int advanceMinutes;
  final String periodicity;
  final List<Widget> extraOptions;
  final VoidCallback onToggle;
  final ValueChanged<String> onPeriodicityChanged;
  final ValueChanged<bool> onAdvanceChanged, onAlarmChanged;
  final ValueChanged<int> onAdvanceMinutesChanged;

  const AttivitaAlarmSection({
    super.key,
    required this.isOpen, required this.onToggle,
    required this.periodicity, required this.onPeriodicityChanged,
    required this.advanceEnabled, required this.onAdvanceChanged,
    required this.advanceMinutes, required this.onAdvanceMinutesChanged,
    required this.alarmEnabled, required this.onAlarmChanged,
    this.extraOptions = const [],
  });

  @override
  Widget build(BuildContext context) => AttivitaAccordion(
              icon: Icons.notifications_none,
              title: 'Notifiche, sveglie e frequenze',
              isOpen: isOpen,
              onToggle: onToggle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ...periodicitaAttivita,
                      if (!periodicitaAttivita.contains(periodicity)) periodicity,
                    ].map((per) {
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
                    title: const Text('Notifica anticipata'),
                    subtitle: const Text('Vibrazione nella barra Android, senza suoneria.'),
                    activeThumbColor: kAppPrimary,
                    value: advanceEnabled,
                    onChanged: onAdvanceChanged,
                  ),
                  if (advanceEnabled)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Anticipo'),
                        DropdownButton<int>(
                          isExpanded: true,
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
                    title: const Text('Sveglia sonora alla scadenza'),
                    subtitle: const Text('Suoneria sveglia di sistema e avviso in Ainapp.'),
                    activeThumbColor: kAppPrimary,
                    value: alarmEnabled,
                    onChanged: onAlarmChanged,
                  ),
                ],
              ),
            );
}
