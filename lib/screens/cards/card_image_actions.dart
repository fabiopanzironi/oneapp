part of 'cards_screen.dart';

mixin _CardImageActions on _CardsStateBase {
  @override
  Future<File?> _risolviFileImmagine(String rawPath) async {
    if (kIsWeb || rawPath.trim().isEmpty) return null;
    final direct = File(rawPath);
    if (await direct.exists()) return direct;

    final fileName = p.basename(rawPath);
    if (fileName.isEmpty) return null;
    final appDir = await getApplicationDocumentsDirectory();
    final candidate = File(p.join(appDir.path, _documents ? 'documenti' : 'cards_ritagliate', fileName));
    if (await candidate.exists()) return candidate;
    return null;
  }

  @override
  Future<void> _cambiaImmagineCarta(FedeltaCard card, ImageSource source) async {
    final img = await _picker.pickImage(source: source, imageQuality: 100);
    if (img == null || card.id == null) return;

    String finalPath = img.path;
    if (!kIsWeb && mounted) {
      final croppedPath = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => CardCropDialog(imageFile: File(img.path), documentMode: _documents),
        ),
      );
      if (croppedPath == null || croppedPath.isEmpty) return;
      finalPath = croppedPath;
    }

    if (!kIsWeb) {
      imageCache.evict(FileImage(File(finalPath)));
      imageCache.clearLiveImages();
    }

    final count = await DatabaseHelper.instance.updateCard(
      card.replaceAttachment(card.imagePath, finalPath), documents: _documents,
    );
    if (_documents && count == 1) await _deleteUnusedManagedFiles([if (card.imagePath != null) card.imagePath!]);
    if (_documents && count == 0) await _deleteUnusedManagedFiles([finalPath]);
    await _loadCards();
  }

  @override
  Future<void> _ritagliaCardEsistente(FedeltaCard card) async {
    if (kIsWeb) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Su Web il ritaglio locale non è supportato: esegui su Windows/Android.'),
          ),
        );
      }
      return;
    }

    if (_isPdf(card.imagePath)) return;
    if (card.imagePath == null || card.imagePath!.trim().isEmpty) {
      _mostraOpzioniImmagine(card);
      return;
    }

    final file = await _risolviFileImmagine(card.imagePath!);
    if (file == null || !await file.exists()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Immagine non trovata sul disco. Scegline una nuova.'),
          ),
        );
      }
      _mostraOpzioniImmagine(card);
      return;
    }

    if (!mounted) return;
    final croppedPath = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => CardCropDialog(imageFile: file, documentMode: _documents),
      ),
    );
    if (croppedPath == null || croppedPath.isEmpty) return;

    imageCache.evict(FileImage(File(croppedPath)));
    imageCache.clearLiveImages();

    if (card.id != null) {
      final count = await DatabaseHelper.instance.updateCard(
        card.replaceAttachment(card.imagePath, croppedPath), documents: _documents,
      );
      if (_documents && count == 1) await _deleteUnusedManagedFiles([if (card.imagePath != null) card.imagePath!]);
      if (_documents && count == 0) await _deleteUnusedManagedFiles([croppedPath]);
      await _loadCards();
    }
  }

  @override
  void _mostraOpzioniImmagine(FedeltaCard card) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!kIsWeb && card.imagePath != null && card.imagePath!.isNotEmpty && !_isPdf(card.imagePath))
              ListTile(
                leading: const Icon(Icons.crop, color: kAppPrimary),
                title: const Text('Ritaglia immagine attuale'),
                onTap: () {
                  Navigator.pop(ctx);
                  _ritagliaCardEsistente(card);
                },
              ),
            if (!kIsWeb)
              ListTile(
                leading: const Icon(Icons.camera_alt, color: kAppPrimary),
                title: const Text('Scatta foto e ritaglia'),
                onTap: () {
                  Navigator.pop(ctx);
                  _cambiaImmagineCarta(card, ImageSource.camera);
                },
              ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: kAppPrimary),
              title: const Text('Scegli da galleria e ritaglia'),
              onTap: () {
                Navigator.pop(ctx);
                _cambiaImmagineCarta(card, ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }
}
