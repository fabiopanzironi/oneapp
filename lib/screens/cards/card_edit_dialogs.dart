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
              ? 'Vuoi davvero eliminare questo $_itemLabel?'
              : 'Vuoi davvero eliminare "${card.nome}"?',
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
      final deleted = await DatabaseHelper.instance.deleteCard(card.id!, documents: _documents);
      if (deleted == 1) await _deleteUnusedManagedFiles(card.attachments);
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
        documents: _documents,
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
  final bool documents;
  final ImagePicker picker;
  final Future<File?> Function(String) resolveImage;

  const _CardEditorSheet({
    this.existing,
    required this.documents,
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
  static const int _maxAttachments = 10;
  final List<String> _files = [];
  int _activeIndex = 0;
  int _coverIndex = 0;
  String? get _imagePath => _files.isEmpty ? null : _files[_activeIndex];
  Future<File?>? _resolvedImage;
  final _generatedFiles = <String>{};
  final Set<String> _keptFiles = {};
  bool _busy = false;
  String? _error;

  bool get _documents => widget.documents;
  bool get _pdf => CardFileActions.isPdf(_imagePath);
  bool get _hasImage => _imagePath != null && _imagePath!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.existing?.nome ?? '');
    _code = TextEditingController(text: widget.existing?.codice ?? '');
    _files.addAll(widget.existing?.attachments ?? const <String>[]);
    final cover = _files.indexOf(widget.existing?.imagePath ?? '');
    _coverIndex = cover < 0 ? 0 : cover;
    _activeIndex = _coverIndex;
    _resolveActive();
  }

  void _resolveActive() {
    final path = _imagePath;
    _resolvedImage = !kIsWeb && path != null && path.trim().isNotEmpty
        ? widget.resolveImage(path)
        : null;
  }

  void _addFiles(Iterable<String> paths) {
    var skipped = false;
    var added = false;
    for (final path in paths) {
      if (path.trim().isEmpty || _files.contains(path)) continue;
      if (_files.length >= _maxAttachments) { skipped = true; break; }
      _files.add(path);
      added = true;
    }
    if (added) {
      _activeIndex = _files.length - 1;
      _resolveActive();
    }
    if (skipped) _error = 'Massimo 10 allegati per elemento.';
  }

  void _selectFile(int index) {
    setState(() {
      _activeIndex = index;
      _resolveActive();
    });
  }

  void _removeActive() {
    if (_files.isEmpty) return;
    setState(() {
      final removed = _activeIndex;
      _files.removeAt(removed);
      if (_files.isEmpty) {
        _activeIndex = 0;
        _coverIndex = 0;
      } else {
        _activeIndex = removed >= _files.length ? _files.length - 1 : removed;
        if (_coverIndex == removed) {
          _coverIndex = _activeIndex;
        } else if (_coverIndex > removed) {
          _coverIndex--;
        }
      }
      _resolveActive();
    });
  }

  Future<void> _removeGeneratedFiles() async {
    if (kIsWeb) return;
    for (final path in _generatedFiles) {
      if (_keptFiles.contains(path)) continue;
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
      final List<XFile> images;
      if (source == ImageSource.gallery) {
        images = await widget.picker.pickMultiImage(imageQuality: 100);
      } else {
        final image = await widget.picker.pickImage(source: source, imageQuality: 100);
        images = image == null ? <XFile>[] : [image];
      }
      if (!mounted || images.isEmpty) return;
      final accepted = <String>[];
      var rejected = false;
      for (final image in images) {
        if (await image.length() > 50 * 1024 * 1024) { rejected = true; continue; }
        accepted.add(image.path);
      }
      if (mounted) setState(() {
        _addFiles(accepted);
        if (rejected) _error = 'Alcuni file superano 50 MB.';
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Impossibile acquisire la foto.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDocument() async {
    if (_busy || kIsWeb) return;
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = null; });
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom,
        allowMultiple: true,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', if (_documents) 'pdf']);
      if (result == null || !mounted) return;
      final accepted = <String>[];
      var rejected = false;
      for (final file in result.files) {
        if (file.path == null || file.size > 50 * 1024 * 1024) { rejected = true; continue; }
        accepted.add(file.path!);
      }
      setState(() {
        _addFiles(accepted);
        if (rejected) _error = 'Alcuni file non sono disponibili o superano 50 MB.';
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Impossibile acquisire il documento.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _export({required bool share}) async {
    if (_busy || kIsWeb || !_hasImage) return;
    setState(() { _busy = true; _error = null; });
    try {
      final file = await widget.resolveImage(_imagePath!);
      if (mounted) await CardFileActions.run(context, file: file,
        title: _name.text.trim(), share: share);
    } catch (_) {
      if (mounted) setState(() => _error = 'Impossibile accedere al file.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _crop() async {
    if (_busy || kIsWeb || !_hasImage || _pdf) return;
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
        MaterialPageRoute(builder: (_) => CardCropDialog(imageFile: file, documentMode: _documents)),
      );
      if (!mounted || path == null || path.isEmpty) return;
      _generatedFiles.add(path);
      setState(() {
        _files[_activeIndex] = path;
        _resolveActive();
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Ritaglio non riuscito.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Picked images can be stored in a temporary gallery/camera cache.
  /// Save a durable local copy before recording the path in SQLite.
  Future<String> _finalFilePath(String path) async {
    if (kIsWeb || (widget.existing?.attachments.contains(path) ?? false) ||
        _generatedFiles.contains(path)) return path;
    final file = await widget.resolveImage(path);
    if (file == null) throw StateError('File non trovato.');
    final dir = Directory(p.join((await getApplicationDocumentsDirectory()).path,
      _documents ? 'documenti' : 'cards_ritagliate'));
    await dir.create(recursive: true);
    final ext = p.extension(path);
    final copied = await file.copy(p.join(dir.path,
      '${_documents ? 'documento' : 'card'}_${DateTime.now().microsecondsSinceEpoch}_${_generatedFiles.length}${ext.isEmpty ? '.jpg' : ext}'));
    _generatedFiles.add(copied.path);
    return copied.path;
  }

  Future<void> _save() async {
    if (_busy) return;
    if (_name.text.trim().isEmpty) {
      _form.currentState?.validate();
      setState(() => _error = _documents ? 'Inserisci una descrizione.' : 'Inserisci il nome della card.');
      return;
    }
    if (!(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = null; });
    try {
      final paths = <String>[];
      for (final file in _files) { paths.add(await _finalFilePath(file)); }
      final cover = paths.isEmpty ? null : paths[_coverIndex];
      final original = widget.existing;
      final card = original == null
          ? FedeltaCard(nome: _name.text.trim(), codice: _code.text.trim(), imagePath: cover, filePaths: paths)
          : original.copyWith(nome: _name.text.trim(), codice: _code.text.trim(),
              imagePath: cover, filePaths: paths, clearImage: cover == null);
      if (original == null) {
        await DatabaseHelper.instance.insertCard(card, documents: _documents);
      } else {
        final count = await DatabaseHelper.instance.updateCard(card, documents: _documents);
        if (count != 1) throw StateError('Card non trovata.');
      }
      _keptFiles.addAll(paths);
      if (original != null) {
        await _deleteUnusedManagedFiles(original.attachments.where((path) => !paths.contains(path)));
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _error = 'Salvataggio non riuscito. Riprova.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _placeholder() => Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(_documents ? Icons.description_outlined : Icons.credit_card, size: 48, color: kAppPrimary),
      SizedBox(height: 8),
      Text(_documents ? 'Nessun file' : 'Nessuna immagine', style: const TextStyle(color: Colors.black54)),
    ]),
  );

  Widget _image({BoxFit fit = BoxFit.contain}) {
    if (!_hasImage) return _placeholder();
    if (_pdf) return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.picture_as_pdf_outlined, size: 48, color: kAppDanger),
      SizedBox(height: 8), Text('Documento PDF · Tocca per aprire'),
    ]));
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
    if (_pdf) {
      final file = await widget.resolveImage(_imagePath!);
      if (!mounted) return;
      if (file == null) { setState(() => _error = 'File non trovato.'); return; }
      final result = await OpenFilex.open(file.path);
      if (mounted && result.type != ResultType.done) setState(() => _error = result.message);
      return;
    }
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
              child: Text(_name.text.trim().isEmpty ? (_documents ? 'Documento' : 'Card') : _name.text.trim(),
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

  Widget _attachmentStrip() {
    if (_files.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 10),
      SizedBox(height: 76, child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _files.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, index) {
          final path = _files[index];
          final selected = index == _activeIndex;
          final isCover = index == _coverIndex;
          return SizedBox(width: 72, child: Material(
            color: selected ? const Color(0xFFEAF2FF) : const Color(0xFFF4F7FB),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9),
              side: BorderSide(color: selected ? kAppPrimary : const Color(0xFFDCE3EA), width: selected ? 2 : 1)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(onTap: _busy ? null : () => _selectFile(index),
              child: Stack(fit: StackFit.expand, children: [
                Column(children: [
                  Expanded(child: Padding(padding: const EdgeInsets.all(4), child: CardFileActions.isPdf(path)
                    ? const Icon(Icons.picture_as_pdf_outlined, color: kAppDanger)
                    : kIsWeb ? Image.network(path, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined))
                    : Image.file(File(path), fit: BoxFit.contain, cacheWidth: 150,
                      errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined)))),
                  Text('File ${index + 1}', style: const TextStyle(fontSize: 11)),
                  const SizedBox(height: 3),
                ]),
                if (isCover) const Positioned(top: 3, right: 3,
                  child: Icon(Icons.star, color: Color(0xFFE7A600), size: 17)),
              ]),
            ),
          ));
        },
      )),
      const SizedBox(height: 4),
      TextButton.icon(
        onPressed: _busy || _coverIndex == _activeIndex ? null :
          () => setState(() => _coverIndex = _activeIndex),
        icon: Icon(_coverIndex == _activeIndex ? Icons.star : Icons.star_border),
        label: Text(_coverIndex == _activeIndex ? 'Anteprima scelta' : 'Usa come anteprima'),
      ),
    ]);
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
                  Expanded(child: Text(_documents ? (editing ? 'Modifica Documento' : 'Nuovo Documento') : (editing ? 'Modifica Card' : 'Nuova Card'),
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
                    _label(_documents ? 'Descrizione' : 'Nome card / negozio'),
                    TextFormField(controller: _name, enabled: !_busy,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      decoration: _decoration(_documents ? 'Es. Patente di guida' : 'Es. Tessera fedeltà', Icons.badge_outlined),
                      validator: (v) => v == null || v.trim().isEmpty ? (_documents ? 'Inserisci una descrizione' : 'Inserisci il nome della card') : null),
                    const SizedBox(height: 16),
                    _label(_documents ? 'Note (facoltative)' : 'Numero / codice'),
                    TextFormField(controller: _code, enabled: !_busy,
                      textInputAction: TextInputAction.done,
                      maxLines: _documents ? 3 : 1,
                      decoration: _decoration(_documents ? 'Es. Scadenza, informazioni utili' : 'Numero o codice della card', _documents ? Icons.notes : Icons.numbers)),
                    const SizedBox(height: 16),
                    _label('Allegati (${_files.length}/$_maxAttachments)'),
                    Center(child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: AspectRatio(
                        aspectRatio: _documents ? 1.15 : 1.586,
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
                    _attachmentStrip(),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 4, children: [
                      OutlinedButton.icon(onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined), label: const Text('Galleria')),
                      if (!kIsWeb)
                        OutlinedButton.icon(onPressed: _busy ? null : () => _pick(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined), label: const Text('Fotocamera')),
                      if (!kIsWeb)
                        OutlinedButton.icon(onPressed: _busy ? null : _pickDocument,
                          icon: const Icon(Icons.attach_file), label: const Text('Allega file')),
                      if (_hasImage && !kIsWeb && !_pdf)
                        OutlinedButton.icon(onPressed: _busy ? null : _crop,
                          icon: const Icon(Icons.crop), label: const Text('Ritaglia')),
                      if (_hasImage) TextButton.icon(
                        onPressed: _busy ? null : _removeActive,
                        icon: const Icon(Icons.delete_outline, color: kAppDanger),
                        label: const Text('Rimuovi selezionato', style: TextStyle(color: kAppDanger))),
                      if (_hasImage && !kIsWeb) ...[
                        OutlinedButton.icon(onPressed: _busy ? null : () => _export(share: true),
                          icon: const Icon(Icons.share_outlined), label: const Text('Condividi')),
                        OutlinedButton.icon(onPressed: _busy ? null : () => _export(share: false),
                          icon: const Icon(Icons.download_outlined), label: const Text('Scarica')),
                      ],
                    ]),
                    const SizedBox(height: 16),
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
                child: SizedBox(width: double.infinity,
                  child: FilledButton(
                    onPressed: _busy ? null : _save,
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1565C0),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    child: const Text('Conferma'),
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
