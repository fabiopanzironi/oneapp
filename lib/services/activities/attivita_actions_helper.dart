import 'package:flutter/material.dart';
import '../../models/scadenza.dart';
import '../database/database_helper.dart';
import '../notifications/alarm_service.dart';

class AttivitaActionsHelper {
  AttivitaActionsHelper._();

  /// Mostra dialog di conferma duplicazione con titolo precompilato "(Copia) <titolo originale>"
  /// modificabile dall'utente prima della copia. Tutti i campi restano identici tranne gli allegati.
  static Future<Scadenza?> duplicaAttivitaConConferma(
    BuildContext context,
    Scadenza originale, {
    VoidCallback? onDuplicated,
  }) async {
    final baseTitle = originale.titolo.trim();
    final suggestedTitle =
        baseTitle.startsWith('(Copia)') ? baseTitle : '(Copia) $baseTitle';
    final controller = TextEditingController(text: suggestedTitle);

    final confirmedTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Duplica attività'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Puoi modificare il titolo prima di creare la copia. Tutti gli altri campi verranno mantenuti (gli allegati non verranno copiati).',
              style: TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Titolo nuova attività',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (val) {
                final trimmed = val.trim();
                if (trimmed.isNotEmpty) {
                  Navigator.of(ctx).pop(trimmed);
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Annulla'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              final trimmed = controller.text.trim();
              if (trimmed.isEmpty) return;
              Navigator.of(ctx).pop(trimmed);
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Duplica'),
          ),
        ],
      ),
    );

    if (confirmedTitle == null || confirmedTitle.trim().isEmpty) {
      return null;
    }

    final copia = originale.copyWith(
      clearId: true,
      eseguita: false,
      clearPagamento: true,
      titolo: confirmedTitle.trim(),
      clearAllegato: true,
      synced: false,
    );

    final insertedId = await DatabaseHelper.instance.insertScadenza(copia);
    final salvata = copia.copyWith(id: insertedId);
    await AlarmService.instance.scheduleAlarmForScadenza(salvata);

    if (onDuplicated != null) {
      onDuplicated();
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Attività duplicata: "${salvata.titolo}"')),
      );
    }

    return salvata;
  }

  /// Widget ben visibile da inserire nella pagina di modifica attività per settarla facilmente come "Eseguita".
  static Widget buildStatoEseguitaBanner({
    required bool eseguita,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: eseguita ? const Color(0xFFE8F5E9) : const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: eseguita ? const Color(0xFF2E7D32) : const Color(0xFFF57C00),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Icon(
            eseguita ? Icons.check_circle : Icons.radio_button_unchecked,
            color: eseguita ? const Color(0xFF2E7D32) : const Color(0xFFF57C00),
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eseguita ? 'Stato: ESEGUITA' : 'Stato: DA ESEGUIRE',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: eseguita ? const Color(0xFF1B5E20) : const Color(0xFFE65100),
                  ),
                ),
                Text(
                  eseguita
                      ? 'Questa attività risulta completata'
                      : 'Tocca lo switch o il pulsante per segnarla come eseguita',
                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: eseguita,
            activeThumbColor: const Color(0xFF2E7D32),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
