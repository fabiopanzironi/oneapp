import 'package:flutter/material.dart';

class CategoriaOutlookStyle {
  final String etichetta;
  final IconData icona;
  final Color colore;

  const CategoriaOutlookStyle({
    required this.etichetta,
    required this.icona,
    required this.colore,
  });
}

CategoriaOutlookStyle infoCategoria(String categoria) {
  final clean = categoria.trim();
  final lower = clean.toLowerCase();
  if (lower.contains('bollett') || lower.contains('uten')) {
    return CategoriaOutlookStyle(
      etichetta: clean.isEmpty ? 'Bollette' : clean,
      icona: Icons.bolt_outlined,
      colore: const Color(0xFFEF6C00),
    );
  }
  if (lower.contains('casa') || lower.contains('affitt') || lower.contains('mutu')) {
    return CategoriaOutlookStyle(
      etichetta: clean.isEmpty ? 'Casa' : clean,
      icona: Icons.home_outlined,
      colore: const Color(0xFF1565C0),
    );
  }
  if (lower.contains('auto') || lower.contains('moto') || lower.contains('assicur')) {
    return CategoriaOutlookStyle(
      etichetta: clean.isEmpty ? 'Auto e Moto' : clean,
      icona: Icons.directions_car_outlined,
      colore: const Color(0xFF2E7D32),
    );
  }
  if (lower.contains('salut') || lower.contains('medic')) {
    return CategoriaOutlookStyle(
      etichetta: clean.isEmpty ? 'Salute' : clean,
      icona: Icons.health_and_safety_outlined,
      colore: const Color(0xFFC62828),
    );
  }
  if (lower.contains('lavor') || lower.contains('fisc')) {
    return CategoriaOutlookStyle(
      etichetta: clean.isEmpty ? 'Lavoro' : clean,
      icona: Icons.work_outline,
      colore: const Color(0xFF6A1B9A),
    );
  }
  return CategoriaOutlookStyle(
    etichetta: clean.isEmpty ? 'Altro' : clean,
    icona: Icons.event_note_outlined,
    colore: const Color(0xFF00838F),
  );
}

