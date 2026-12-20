part of 'update_prompt_service.dart';

Future<bool?> _showUpdateDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      icon: Icon(
        Icons.system_update_alt_rounded,
        color: Theme.of(dialogContext).colorScheme.primary,
        size: 38,
      ),
      title: const Text(
        'Aggiornamento disponibile',
        textAlign: TextAlign.center,
      ),
      content: const Text(
        'È disponibile una nuova versione di Ainapp su Google Play. '
        'Aggiorna l’app per ricevere le ultime novità e i miglioramenti.',
        textAlign: TextAlign.center,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Più tardi'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Aggiorna ora'),
        ),
      ],
    ),
  );
}
