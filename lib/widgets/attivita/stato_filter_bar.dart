import 'package:flutter/material.dart';

enum FiltroStatoReminder { tutte, attive, scadute, eseguite, eliminate }

class StatoFilterBar extends StatelessWidget {
  final FiltroStatoReminder filter;
  final bool showCompleted;
  final int scaduteCount;
  final int eseguiteCount;
  final int? deletedCount;
  final Color overdueTextColor;
  final void Function(FiltroStatoReminder, bool) onChanged;

  const StatoFilterBar({
    super.key,
    required this.filter,
    required this.showCompleted,
    required this.scaduteCount,
    required this.eseguiteCount,
    this.deletedCount,
    required this.onChanged,
    this.overdueTextColor = const Color(0xFF990A2C),
  });

  @override
  Widget build(BuildContext context) {
    if (deletedCount != null) return _compactDashboard(context);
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
              color: filter == FiltroStatoReminder.attive
                  ? Colors.white
                  : Colors.black87,
              fontWeight: FontWeight.w600,
            ),
            onSelected: (_) => onChanged(FiltroStatoReminder.attive, false),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            label: Text(
              scaduteCount > 0 ? 'Scadute ($scaduteCount)' : 'Scadute',
            ),
            selected: filter == FiltroStatoReminder.scadute,
            selectedColor: const Color(0xFFC62828),
            backgroundColor: scaduteCount > 0
                ? const Color(0xFFFFEBEE)
                : Colors.white,
            side: BorderSide(
              color: scaduteCount > 0
                  ? const Color(0xFFC62828)
                  : Colors.grey.shade300,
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
              eseguiteCount > 0
                  ? 'Eseguite ($eseguiteCount)'
                  : 'Eseguite (Nascoste)',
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
              selected
                  ? FiltroStatoReminder.eseguite
                  : (filter == FiltroStatoReminder.eseguite
                        ? FiltroStatoReminder.tutte
                        : filter),
              selected,
            ),
          ),
        ],
      ),
    );
  }

  Widget _compactDashboard(BuildContext context) {
    Widget chip(
      String label,
      FiltroStatoReminder value, {
      required Color selectedColor,
      Color background = Colors.white,
      Color textColor = Colors.black87,
      Color borderColor = const Color(0xFFD5D8DB),
      IconData? icon,
    }) {
      final selected = filter == value;
      void select() => onChanged(
        value == FiltroStatoReminder.eseguite && selected
            ? FiltroStatoReminder.tutte
            : value,
        value == FiltroStatoReminder.eseguite && !selected,
      );
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        onTap: select,
        excludeSemantics: true,
        child: Material(
          color: selected ? selectedColor : background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9),
            side: BorderSide(color: selected ? selectedColor : borderColor),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: select,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(
                        icon,
                        size: 13,
                        color: selected ? Colors.white : textColor,
                      ),
                      const SizedBox(width: 2),
                    ],
                    Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final widgets = [
      chip(
        'Tutte',
        FiltroStatoReminder.tutte,
        selectedColor: const Color(0xFF37474F),
      ),
      chip(
        'Attive',
        FiltroStatoReminder.attive,
        selectedColor: const Color(0xFF1565C0),
      ),
      chip(
        scaduteCount > 0 ? 'Scadute ($scaduteCount)' : 'Scadute',
        FiltroStatoReminder.scadute,
        selectedColor: const Color(0xFFC62828),
        background: scaduteCount > 0 ? const Color(0xFFFFEBEE) : Colors.white,
        borderColor: scaduteCount > 0
            ? const Color(0xFFC62828)
            : const Color(0xFFD5D8DB),
        textColor: scaduteCount > 0 ? overdueTextColor : Colors.black87,
      ),
      chip(
        eseguiteCount > 0 ? 'Eseguite ($eseguiteCount)' : 'Eseguite',
        FiltroStatoReminder.eseguite,
        selectedColor: const Color(0xFF455A64),
      ),
      chip(
        deletedCount! > 0 ? 'Eliminate ($deletedCount)' : 'Eliminate',
        FiltroStatoReminder.eliminate,
        selectedColor: const Color(0xFF455A64),
        textColor: Colors.blueGrey,
        icon: Icons.delete_outline,
      ),
    ];
    const weights = [46, 49, 73, 76, 91];
    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText = MediaQuery.textScalerOf(context).scale(11.5) > 14;
        if (constraints.maxWidth < 310 || largeText) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < widgets.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  SizedBox(
                    width: weights[i] * (largeText ? 1.6 : 1.0),
                    child: widgets[i],
                  ),
                ],
              ],
            ),
          );
        }
        return Row(
          children: [
            for (var i = 0; i < widgets.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(flex: weights[i], child: widgets[i]),
            ],
          ],
        );
      },
    );
  }
}
