import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../models/scadenza.dart';
import '../services/allegato_attivita_helper.dart';
import '../services/attivita_actions_helper.dart';

/// Scheda/riga attività con pulsanti ben visibili per:
/// - segnare/togliere "Eseguita"
/// - duplicare l'attività ("Copia") con titolo modificabile
/// - aprire l'allegato con il programma del sistema
class AttivitaAzioniVisibiliCard extends StatelessWidget {
  final Scadenza attivita;
  final VoidCallback? onTapModifica;
  final ValueChanged<bool>? onToggleEseguita;
  final VoidCallback? onDuplicata;

  const AttivitaAzioniVisibiliCard({
    super.key,
    required this.attivita,
    this.onTapModifica,
    this.onToggleEseguita,
    this.onDuplicata,
  });

  String _formatData(DateTime d) {
    final gg = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$gg/$mm/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isDone = attivita.eseguita;
    final hasAllegato =
        attivita.allegatoPath != null && attivita.allegatoPath!.trim().isNotEmpty;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isDone ? const Color(0xFF66BB6A) : Colors.grey.shade300,
          width: isDone ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTapModifica,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          attivita.titolo,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            decoration:
                                isDone ? TextDecoration.lineThrough : null,
                            color: isDone ? Colors.black54 : Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              attivita.categoria,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1565C0),
                              ),
                            ),
                            Text(
                              'Scad. ${_formatData(attivita.dataScadenza)}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Colors.black54,
                              ),
                            ),
                            if (attivita.importo != null)
                              Text(
                                attivita.importoFormattato,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Badge stato ben visibile
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isDone
                          ? const Color(0xFFE8F5E9)
                          : const Color(0xFFFFF3E0),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isDone ? 'ESEGUITA' : 'DA FARE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isDone
                            ? const Color(0xFF2E7D32)
                            : const Color(0xFFE65100),
                      ),
                    ),
                  ),
                ],
              ),
              if (hasAllegato) ...[
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => AllegatoAttivitaHelper.apriAllegatoConProgramma(
                    context,
                    attivita.allegatoPath,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.attach_file,
                        size: 16,
                        color: Color(0xFF1565C0),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          p.basename(attivita.allegatoPath!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF1565C0),
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const Divider(height: 18),
              // Barra azioni ben visibile con "Eseguita" e "Copia" sempre esposti
              Row(
                children: [
                  Expanded(
                    child: isDone
                        ? OutlinedButton.icon(
                            onPressed: onToggleEseguita == null
                                ? null
                                : () => onToggleEseguita!(false),
                            icon: const Icon(Icons.undo, size: 18),
                            label: const Text('Segna da fare'),
                          )
                        : ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2E7D32),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: onToggleEseguita == null
                                ? null
                                : () => onToggleEseguita!(true),
                            icon: const Icon(Icons.check_circle_outline, size: 18),
                            label: const Text('Eseguita'),
                          ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final copiada =
                          await AttivitaActionsHelper.duplicaAttivitaConConferma(
                        context,
                        attivita,
                        onDuplicated: onDuplicata,
                      );
                      if (copiada != null && onDuplicata != null) {
                        onDuplicata!();
                      }
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Copia'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
