import 'package:flutter/material.dart';

class TutteChipStyle {
  TutteChipStyle._();

  // Grigio chiaro per chip / filtro "Tutte" (evita il nero)
  static const Color backgroundColor = Color(0xFFE8EAED);
  static const Color selectedBackgroundColor = Color(0xFFDADCE0);
  static const Color textColor = Color(0xFF202124);
  static const Color borderColor = Color(0xFFDADCE0);

  static ButtonStyle elevatedButtonStyle({double radius = 20}) {
    return ElevatedButton.styleFrom(
      backgroundColor: backgroundColor,
      foregroundColor: textColor,
      disabledBackgroundColor: backgroundColor,
      disabledForegroundColor: textColor,
      elevation: 0,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: const BorderSide(color: borderColor),
      ),
    );
  }

  static ButtonStyle outlinedButtonStyle({double radius = 20}) {
    return OutlinedButton.styleFrom(
      backgroundColor: backgroundColor,
      foregroundColor: textColor,
      disabledBackgroundColor: backgroundColor,
      disabledForegroundColor: textColor,
      side: const BorderSide(color: borderColor),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  static Widget buildTutteChip({
    required bool selected,
    required VoidCallback onSelected,
    String label = 'Tutte',
    Widget? avatar,
  }) {
    return ChoiceChip(
      label: Text(
        label,
        style: const TextStyle(
          color: textColor,
          fontWeight: FontWeight.w600,
        ),
      ),
      avatar: avatar,
      selected: selected,
      backgroundColor: backgroundColor,
      selectedColor: selected ? selectedBackgroundColor : backgroundColor,
      side: const BorderSide(color: borderColor),
      checkmarkColor: textColor,
      onSelected: (_) => onSelected(),
    );
  }
}
