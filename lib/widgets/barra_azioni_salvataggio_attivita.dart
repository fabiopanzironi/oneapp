import 'package:flutter/material.dart';
import '../models/scadenza.dart';
import '../services/attivita_actions_helper.dart';

/// Barra azioni per la schermata di modifica/dettaglio attività:
/// posiziona "Eseguita" e "Copia" SEMPRE a sinistra del pulsante "Salva".
class BarraAzioniSalvataggioAttivita extends StatelessWidget {
  final Scadenza attivita;
  final bool eseguita;
  final ValueChanged<bool> onEseguitaChanged;
  final VoidCallback onSalva;
  final VoidCallback? onDuplicata;
  final bool salvataggioInCorso;

  const BarraAzioniSalvataggioAttivita({
    super.key,
    required this.attivita,
    required this.eseguita,
    required this.onEseguitaChanged,
    required this.onSalva,
    this.onDuplicata,
    this.salvataggioInCorso = false,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            // 1. Pulsante "Eseguita" a sinistra del pulsante "Salva"
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor:
                    eseguita ? const Color(0xFF2E7D32) : Colors.black87,
                side: BorderSide(
                  color: eseguita ? const Color(0xFF2E7D32) : Colors.grey.shade400,
                  width: eseguita ? 1.5 : 1,
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              ),
              onPressed: salvataggioInCorso
                  ? null
                  : () => onEseguitaChanged(!eseguita),
              icon: Icon(
                eseguita
                    ? Icons.check_circle
                    : Icons.check_circle_outline,
                size: 18,
              ),
              label: const Text('Eseguita'),
            ),
            const SizedBox(width: 8),
            // 2. Pulsante "Copia" a sinistra del pulsante "Salva"
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              ),
              onPressed: salvataggioInCorso
                  ? null
                  : () async {
                      final copiada =
                          await AttivitaActionsHelper.duplicaAttivitaConConferma(
                        context,
                        attivita.copyWith(eseguita: eseguita),
                        onDuplicated: onDuplicata,
                      );
                      if (copiada != null && onDuplicata != null) {
                        onDuplicata!();
                      }
                    },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copia'),
            ),
            const SizedBox(width: 8),
            // 3. Pulsante "Salva" all'estrema destra (con "Eseguita" e "Copia" subito a sinistra)
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1565C0),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                onPressed: salvataggioInCorso ? null : onSalva,
                icon: salvataggioInCorso
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined, size: 18),
                label: const Text('Salva'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
