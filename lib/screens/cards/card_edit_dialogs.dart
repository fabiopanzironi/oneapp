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
  Future<void> _aggiungiCartaDialog() => _apriEditorCard();

  @override
  Future<void> _modificaCartaDialog(FedeltaCard card) => _apriEditorCard(card);

  Future<void> _apriEditorCard([FedeltaCard? card]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (ctx) => _CardEditorSheet(
        existing: card,
        picker: _picker,
        resolveImage: _risolviFileImmagine,
      ),
    );
    if (saved == true && mounted) await _loadCards();
  }
}

/// One editor for new and existing cards. All changes remain in the editor
/// until the user saves, including image replacement and removal.
class _CardEditorSheet extends StatefulWidget {
  final FedeltaCard? existing;
  final ImagePicker picker;
  final Future<File?> Function(String) resolveImage;

  const _CardEditorSheet({
    this.existing,
    required this.picker,
    required this.resolveImage,
  });

  @override
  State<_CardEditorSheet> createState() => _CardEditorSheetState();
}

class _CardEditorSheetState extends State<_CardEditorSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _code;
  String? _imagePath;
  Future<File?>? _resolvedImage;
  final _generatedFiles = <String>{};
  String? _keptFile;
  bool _busy = false;
  String? _error;

  bool get _hasImage => _imagePath != null && _imagePath!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.existing?.nome ?? '');
    _code = TextEditingController(text: widget.existing?.codice ?? '');
    _setImage(widget.existing?.imagePath);
  }

  void _setImage(String? path) {
    _imagePath = path;
    _resolvedImage = !kIsWeb && path != null && path.trim().isNotEmpty
        ? widget.resolveImage(path)
        : null;
  }

  Future<void> _removeGeneratedFiles() async {
    if (kIsWeb) return;
    for (final path in _generatedFiles) {
      if (path == _keptFile) continue;
      try { await File(path).delete(); } catch (_) {}
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    unawaited(_removeGeneratedFiles());
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = null; });
    try {
      final image = await widget.picker.pickImage(source: source, imageQuality: 100);
      if (image != null && mounted) setState(() => _setImage(image.path));
    } catch (_) {
      if (mounted) setState(() => _error = 'Impossibile acquisire la foto.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _crop() async {
    if (_busy || kIsWeb || !_hasImage) return;
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = null; });
    try {
      final file = await widget.resolveImage(_imagePath!);
      if (!mounted) return;
      if (file == null) {
        setState(() => _error = 'Immagine non trovata. Scegline una nuova.');
        return;
      }
      final path = await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => CardCropDialog(imageFile: file)),
      );
      if (!mounted || path == null || path.isEmpty) return;
      _generatedFiles.add(path);
      setState(() => _setImage(path));
    } catch (_) {
      if (mounted) setState(() => _error = 'Ritaglio non riuscito.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Picked images can be stored in a temporary gallery/camera cache.
  /// Save a durable local copy before recording the path in SQLite.
  Future<String?> _finalImagePath() async {
    final path = _imagePath;
    if (path == null || path.isEmpty || kIsWeb || path == widget.existing?.imagePath ||
        _generatedFiles.contains(path)) return path;
    final file = await widget.resolveImage(path);
    if (file == null) throw StateError('Immagine non trovata.');
    final dir = Directory(p.join((await getApplicationDocumentsDirectory()).path, 'cards_ritagliate'));
    await dir.create(recursive: true);
    final ext = p.extension(path);
    final copied = await file.copy(p.join(dir.path, 'card_${DateTime.now().microsecondsSinceEpoch}${ext.isEmpty ? '.jpg' : ext}'));
    _generatedFiles.add(copied.path);
    return copied.path;
  }

  Future<void> _save() async {
    if (_busy) return;
    if (_name.text.trim().isEmpty) {
      _form.currentState?.validate();
      setState(() => _error = 'Inserisci il nome della card.');
      return;
    }
    if (!(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = null; });
    try {
      final path = await _finalImagePath();
      final original = widget.existing;
      final card = original == null
          ? FedeltaCard(nome: _name.text.trim(), codice: _code.text.trim(), imagePath: path)
          : original.copyWith(nome: _name.text.trim(), codice: _code.text.trim(),
              imagePath: path, clearImage: path == null);
      if (original == null) {
        await DatabaseHelper.instance.insertCard(card);
      } else {
        final count = await DatabaseHelper.instance.updateCard(card);
        if (count != 1) throw StateError('Card non trovata.');
      }
      _keptFile = path;
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _error = 'Salvataggio non riuscito. Riprova.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _placeholder() => const Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.credit_card, size: 48, color: kAppPrimary),
      SizedBox(height: 8),
      Text('Nessuna immagine', style: TextStyle(color: Colors.black54)),
    ]),
  );

  Widget _image({BoxFit fit = BoxFit.contain}) {
    if (!_hasImage) return _placeholder();
    if (kIsWeb) return Image.network(_imagePath!, fit: fit,
      filterQuality: FilterQuality.high, errorBuilder: (_, __, ___) => _placeholder());
    return FutureBuilder<File?>(
      future: _resolvedImage,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final file = snap.data;
        if (file == null) return _placeholder();
        return Image.file(file, key: ValueKey(file.path), fit: fit,
          filterQuality: FilterQuality.high, errorBuilder: (_, __, ___) => _placeholder());
      },
    );
  }

  Future<void> _preview() async {
    if (_busy || !_hasImage) return;
    FocusScope.of(context).unfocus();
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.white,
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar: const OneAppTopHeader(),
          body: SafeArea(child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_name.text.trim().isEmpty ? 'Card' : _name.text.trim(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 23, color: kAppPrimary)),
            ),
            Expanded(child: Center(child: InteractiveViewer(
              minScale: 0.8, maxScale: 5,
              child: SizedBox(width: double.infinity, child: _image()),
            ))),
            if (_code.text.trim().isNotEmpty)
              Padding(padding: const EdgeInsets.all(18),
                child: SelectableText(_code.text.trim(), textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20))),
          ])),
        ),
      ),
    );
  }

  InputDecoration _decoration(String hint, IconData icon) => InputDecoration(
    hintText: hint, prefixIcon: Icon(icon, color: kAppPrimary),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.grey.shade300)),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
  );

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return PopScope(
      canPop: !_busy,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 150),
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: FractionallySizedBox(
          heightFactor: .93,
          child: SafeArea(top: false, child: Column(
            children: [
              const SizedBox(height: 12),
              Container(width: 38, height: 4, decoration: BoxDecoration(
                color: const Color(0xFFC8CFD8), borderRadius: BorderRadius.circular(4))),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 12, 8),
                child: Row(children: [
                  Expanded(child: Text(editing ? 'Modifica Card' : 'Nuova Card',
                    style: const TextStyle(color: kAppPrimary, fontSize: 23, fontWeight: FontWeight.w700))),
                  IconButton(tooltip: 'Chiudi senza salvare',
                    onPressed: _busy ? null : () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close, color: Colors.black54)),
                ]),
              ),
              Expanded(child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  children: [
                    _label('Immagine della card'),
                    Center(child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: AspectRatio(
                        aspectRatio: 1.586,
                        child: Material(
                          color: const Color(0xFFF4F7FB),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: Color(0xFFDCE3EA))),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(onTap: _hasImage && !_busy ? _preview : null,
                            child: Stack(fit: StackFit.expand, children: [
                              Padding(padding: const EdgeInsets.all(8), child: _image()),
                              if (_hasImage) const Positioned(
                                right: 12, bottom: 12, child: CircleAvatar(
                                  radius: 17, backgroundColor: Colors.white,
                                  child: Icon(Icons.zoom_in, color: kAppPrimary, size: 21))),
                            ]),
                          ),
                        ),
                      ),
                    )),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 4, children: [
                      OutlinedButton.icon(onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined), label: const Text('Galleria')),
                      if (!kIsWeb)
                        OutlinedButton.icon(onPressed: _busy ? null : () => _pick(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined), label: const Text('Fotocamera')),
                      if (_hasImage && !kIsWeb)
                        OutlinedButton.icon(onPressed: _busy ? null : _crop,
                          icon: const Icon(Icons.crop), label: const Text('Ritaglia')),
                      if (_hasImage) TextButton.icon(
                        onPressed: _busy ? null : () => setState(() => _setImage(null)),
                        icon: const Icon(Icons.delete_outline, color: kAppDanger),
                        label: const Text('Rimuovi foto', style: TextStyle(color: kAppDanger))),
                    ]),
                    const SizedBox(height: 16),
                    _label('Nome card / negozio'),
                    TextFormField(controller: _name, enabled: !_busy,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      decoration: _decoration('Es. Tessera fedeltà', Icons.badge_outlined),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Inserisci il nome della card' : null),
                    const SizedBox(height: 16),
                    _label('Numero / codice'),
                    TextFormField(controller: _code, enabled: !_busy,
                      textInputAction: TextInputAction.done,
                      decoration: _decoration('Numero o codice della card', Icons.numbers)),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, style: const TextStyle(color: kAppDanger)),
                    ],
                  ],
                ),
              )),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: SizedBox(width: double.infinity, height: 52,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _save,
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1565C0),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26))),
                    icon: _busy ? const SizedBox(width: 19, height: 19,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check),
                    label: const Text('Salva e chiudi',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ],
          )),
        ),
      ),
    );
  }
}
