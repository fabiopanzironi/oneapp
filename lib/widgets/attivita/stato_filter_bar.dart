import 'package:flutter/material.dart';

enum FiltroStatoReminder { tutte, attive, scadute, eseguite }

class StatoFilterBar extends StatelessWidget {
  final FiltroStatoReminder filter;
  final bool showCompleted;
  final int scaduteCount;
  final int eseguiteCount;
  final Color overdueTextColor;
  final void Function(FiltroStatoReminder, bool) onChanged;

  const StatoFilterBar({
    super.key,
    required this.filter,
    required this.showCompleted,
    required this.scaduteCount,
    required this.eseguiteCount,
    required this.onChanged,
    this.overdueTextColor = const Color(0xFF990A2C),
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('Tutte'),
            selected: filter == FiltroStatoReminder.tutte && !showCompleted,
            selectedColor: const Color(0xFF37474F),
            labelStyle: TextStyle(
              color: (filter == FiltroStatoReminder.tutte && !showCompleted)
                  ? Colors.white
                  : Colors.black87,
              fontWeight: FontWeight.w600,
            ),
            onSelected: (_) => onChanged(FiltroStatoReminder.tutte, false),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            label: const Text('Attive'),
            selected: filter == FiltroStatoReminder.attive,
            selectedColor: const Color(0xFF1565C0),
            labelStyle: TextStyle(
              color: filter == FiltroStatoReminder.attive ? Colors.white : Colors.black87,
              fontWeight: FontWeight.w600,
            ),
            onSelected: (_) => onChanged(FiltroStatoReminder.attive, false),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            label: Text(scaduteCount > 0 ? 'Scadute ($scaduteCount)' : 'Scadute'),
            selected: filter == FiltroStatoReminder.scadute,
            selectedColor: const Color(0xFFC62828),
            backgroundColor: scaduteCount > 0 ? const Color(0xFFFFEBEE) : Colors.white,
            side: BorderSide(
              color: scaduteCount > 0 ? const Color(0xFFC62828) : Colors.grey.shade300,
            ),
            labelStyle: TextStyle(
              color: filter == FiltroStatoReminder.scadute
                  ? Colors.white
                  : (scaduteCount > 0 ? overdueTextColor : Colors.black87),
              fontWeight: FontWeight.bold,
            ),
            onSelected: (_) => onChanged(FiltroStatoReminder.scadute, false),
          ),
          const SizedBox(width: 8),
          FilterChip(
            avatar: Icon(
              showCompleted || filter == FiltroStatoReminder.eseguite
                  ? Icons.visibility
                  : Icons.visibility_off,
              size: 16,
              color: (showCompleted || filter == FiltroStatoReminder.eseguite)
                  ? Colors.white
                  : Colors.black54,
            ),
            label: Text(
              eseguiteCount > 0 ? 'Eseguite ($eseguiteCount)' : 'Eseguite (Nascoste)',
            ),
            selected: showCompleted || filter == FiltroStatoReminder.eseguite,
            selectedColor: const Color(0xFF455A64),
            labelStyle: TextStyle(
              color: (showCompleted || filter == FiltroStatoReminder.eseguite)
                  ? Colors.white
                  : Colors.black54,
              fontWeight: FontWeight.w600,
            ),
            onSelected: (selected) => onChanged(
              selected ? FiltroStatoReminder.eseguite
                  : (filter == FiltroStatoReminder.eseguite ? FiltroStatoReminder.tutte : filter),
              selected,
            ),
          ),
        ],
      ),
    );
  }
}
