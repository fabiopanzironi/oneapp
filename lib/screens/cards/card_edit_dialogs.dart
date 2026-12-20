part of 'cards_screen.dart';

mixin _CardEditDialogs on _CardsStateBase {
  @override
  Future<void> _confermaEliminaCard(FedeltaCard card) async {
    if (card.id == null) return;
    final conferma = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Conferma eliminazione'),
        content: Text(
          card.nome.trim().isEmpty
              ? 'Vuoi davvero eliminare questa card?'
              : 'Vuoi davvero eliminare la card "${card.nome}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annulla'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kAppDanger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );

    if (conferma == true) {
      await DatabaseHelper.instance.deleteCard(card.id!);
      await _loadCards();
    }
  }

  @override
  Future<void> _aggiungiCartaDialog() async {
    final nomeCtrl = TextEditingController();
    final codiceCtrl = TextEditingController();
    String? pickedPath;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nuova Carta Fedeltà'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nomeCtrl,
                decoration: const InputDecoration(labelText: 'Nome carta / negozio'),
              ),
              TextField(
                controller: codiceCtrl,
                decoration: const InputDecoration(labelText: 'Numero / codice'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final img = await _picker.pickImage(
                    source: ImageSource.gallery,
                    imageQuality: 100,
                  );
                  if (img == null) return;
                  String chosen = img.path;
                  if (!kIsWeb && mounted) {
                    final cropped = await Navigator.of(context).push<String>(
                      MaterialPageRoute(
                        builder: (_) => CardCropDialog(imageFile: File(img.path)),
                      ),
                    );
                    if (cropped != null && cropped.isNotEmpty) {
                      chosen = cropped;
                    }
                  }
                  setDialogState(() => pickedPath = chosen);
                },
                icon: const Icon(Icons.crop),
                label: Text(
                  pickedPath == null
                      ? 'Scegli e ritaglia foto (opzionale)'
                      : 'Foto ritagliata pronta',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
            ElevatedButton(
              onPressed: () async {
                if (nomeCtrl.text.trim().isEmpty) return;
                await DatabaseHelper.instance.insertCard(
                  FedeltaCard(
                    nome: nomeCtrl.text.trim(),
                    codice: codiceCtrl.text.trim(),
                    imagePath: pickedPath,
                    sortOrder: _cards.length,
                  ),
                );
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadCards();
              },
              child: const Text('Salva'),
            ),
          ],
        ),
      ),
    );
  }
}
