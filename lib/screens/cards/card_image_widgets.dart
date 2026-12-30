part of 'cards_screen.dart';

mixin _CardImageWidgets on _CardsStateBase {
  @override
  Widget _buildFullResImage(String path, {BoxFit fit = BoxFit.contain, double? width, double? height}) {
    if (_isPdf(path)) return const Icon(Icons.picture_as_pdf_outlined, size: 36, color: kAppPrimary);
    if (kIsWeb) {
      return Image.network(
        path,
        key: ValueKey(path),
        width: width,
        height: height,
        fit: fit,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => const Icon(Icons.credit_card, size: 48, color: kAppPrimary),
      );
    }
    return Image.file(
      File(path),
      key: ValueKey(path),
      width: width,
      height: height,
      fit: fit,
      filterQuality: FilterQuality.high,
      cacheWidth: width == null ? null : (width * 3).round(),
      errorBuilder: (_, __, ___) => const Icon(Icons.credit_card, size: 48, color: kAppPrimary),
    );
  }

  @override
  Widget _buildCardPreview(FedeltaCard card) {
    if (card.imagePath == null || card.imagePath!.isEmpty) {
      return Icon(_documents ? Icons.description_outlined : Icons.credit_card, size: 36, color: kAppPrimary);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: _buildFullResImage(
        card.imagePath!,
        width: 44,
        height: 36,
        fit: _documents ? BoxFit.contain : BoxFit.cover,
      ),
    );
  }

  @override
  Future<void> _visualizzaCartaNitida(FedeltaCard card) async {
    if (_isPdf(card.imagePath)) {
      final file = await _risolviFileImmagine(card.imagePath!);
      if (file != null) await OpenFilex.open(file.path);
      return;
    }
    await showDialog(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(card.nome),
            actions: [
              IconButton(
                icon: const Icon(Icons.crop),
                tooltip: 'Ritaglia card',
                onPressed: () {
                  Navigator.pop(ctx);
                  _ritagliaCardEsistente(card);
                },
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: card.imagePath == null || card.imagePath!.isEmpty
                    ? const Center(
                        child: Text(
                          'Nessuna immagine associata a questa card',
                          style: TextStyle(color: Colors.white70),
                        ),
                      )
                    : InteractiveViewer(
                        minScale: 0.8,
                        maxScale: 5.0,
                        child: Center(
                          child: _buildFullResImage(
                            card.imagePath!,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
              ),
              if (card.codice.isNotEmpty)
                Container(
                  width: double.infinity,
                  color: Colors.grey.shade900,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: SelectableText(
                    'Codice: ${card.codice}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
