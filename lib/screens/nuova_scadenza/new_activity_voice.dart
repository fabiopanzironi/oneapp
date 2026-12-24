part of 'nuova_scadenza_screen.dart';

mixin _NewActivityVoice on _NewActivityStateBase {
  @override
  Future<void> _dettaAttivita() async {
    if (_voiceBusy || _savingActivity) return;
    FocusScope.of(context).unfocus();
    setState(() => _voiceBusy = true);
    try {
      final transcript = await recordOfflineActivity(context);
      if (!mounted || transcript == null) return;
      final categories = List<String>.of(_categorie);
      final defaultCategory =
          _categoria ?? (categories.isEmpty ? 'Altro' : categories.first);
      final reference = DateTime.now();
      final systemImages = await _loadSystemActivityImages();
      final categoryImages = await CategoryService.instance.getAllCategoryIcons(
        categories: {...categories, defaultCategory},
      );
      if (!mounted) return;
      final selected = await showVoiceBottomSheet<_VoiceReviewResult>(
        context: context,
        builder: (_) => _VoiceActivityReview(
          transcript: transcript,
          categories: categories,
          reference: reference,
          defaultCategory: defaultCategory,
          systemImages: systemImages,
          categoryImages: categoryImages,
          initialImagePath: _imagePath,
          imageChosenByUser: _iconaPersonalizzataUtente,
          defaultAmount: parseAttivitaImporto(_importoCtrl.text),
          defaultIncome: _isEntrata,
          periodicity: _periodicita,
          occurrences: _calcolaNumeroOccorrenze(),
          alarm: _svegliaAttiva,
          advance: _svegliaAnticipoAttiva ? _minutiAnticipoSveglia : null,
          notes: _noteCtrl.text,
          attachments: _allegatiPaths.length,
        ),
      );
      if (!mounted || selected == null) return;
      final draft = selected.draft;
      final cat = draft.category;
      setState(() {
        if (draft.title.isNotEmpty) _titoloCtrl.text = draft.title;
        if (draft.date != null &&
            draft.date!.year >= 2020 &&
            draft.date!.year <= 2040) {
          _dataScadenza = draft.date!;
        }
        if (draft.hour != null && draft.minute != null) {
          _oraSveglia = TimeOfDay(hour: draft.hour!, minute: draft.minute!);
        }
        if (cat != null) _categoria = cat;
        if (!_iconaPersonalizzataUtente) _imagePath = selected.imagePath;
        if (draft.amount != null) {
          _importoCtrl.text = draft.amount!.toStringAsFixed(2);
          _importoAperto = true;
        }
        if (draft.isIncome != null) _isEntrata = draft.isIncome!;
      });
      if (selected.save && draft.complete) await _salva();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Impossibile completare la dettatura: $e')),
        );
    } finally {
      if (mounted) setState(() => _voiceBusy = false);
    }
  }
}

class _VoiceReviewResult {
  final VoiceActivityDraft draft;
  final bool save;
  final String? imagePath;
  const _VoiceReviewResult(this.draft, this.save, this.imagePath);
}

class _VoiceActivityReview extends StatefulWidget {
  final String transcript;
  final List<String> categories;
  final DateTime reference;
  final String defaultCategory;
  final List<String> systemImages;
  final Map<String, String> categoryImages;
  final String? initialImagePath;
  final bool imageChosenByUser;
  final double? defaultAmount;
  final bool defaultIncome;
  final String periodicity;
  final int occurrences;
  final bool alarm;
  final int? advance;
  final String notes;
  final int attachments;

  const _VoiceActivityReview({
    required this.transcript,
    required this.categories,
    required this.reference,
    required this.defaultCategory,
    required this.systemImages,
    required this.categoryImages,
    required this.initialImagePath,
    required this.imageChosenByUser,
    required this.defaultAmount,
    required this.defaultIncome,
    required this.periodicity,
    required this.occurrences,
    required this.alarm,
    required this.advance,
    required this.notes,
    required this.attachments,
  });

  @override
  State<_VoiceActivityReview> createState() => _VoiceActivityReviewState();
}

class _VoiceActivityReviewState extends State<_VoiceActivityReview> {
  late final TextEditingController _transcript = TextEditingController(
    text: widget.transcript,
  );

  static const _confirmationChannel = MethodChannel(
    'ainapp/offline_voice_confirmation',
  );
  bool _confirming = false;
  bool _closingReview = false;
  int _confirmationGeneration = 0;
  String _voiceStatus = 'Preparazione del riepilogo vocale…';

  VoiceActivityDraft _currentDraft() => VoiceActivityParser.parse(
    _transcript.text,
    now: widget.reference,
    categories: widget.categories,
  );

  String? _imageForDraft(VoiceActivityDraft draft) {
    final category = draft.category ?? widget.defaultCategory;
    return ActivityImageSelector.choose(
      title: draft.title,
      systemImages: widget.systemImages,
      category: category,
      categoryImage: widget.categoryImages[category.trim().toLowerCase()],
      currentImage:
          widget.imageChosenByUser || category == widget.defaultCategory
          ? widget.initialImagePath
          : null,
      userSelected: widget.imageChosenByUser,
    );
  }

  _VoiceReviewResult _reviewResult(VoiceActivityDraft draft, bool save) =>
      _VoiceReviewResult(draft, save, _imageForDraft(draft));

  @override
  void initState() {
    super.initState();
    _confirmationChannel.setMethodCallHandler((call) async {
      if (!mounted || !_confirming || _closingReview) return;
      final status = switch (call.method) {
        'speaking' => 'Sto leggendo il riepilogo…',
        'listening' => 'Sto ascoltando. Rispondi sì oppure no.',
        'processing' => 'Sto interpretando la risposta…',
        _ => null,
      };
      if (status != null) setState(() => _voiceStatus = status);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_closingReview) unawaited(_startVoiceConfirmation());
    });
  }

  String _summary(VoiceActivityDraft draft) => buildVoiceActivitySummary(
    draft,
    defaultCategory: widget.defaultCategory,
    defaultAmount: widget.defaultAmount,
    defaultIncome: widget.defaultIncome,
    periodicity: widget.periodicity,
    occurrences: widget.occurrences,
    alarm: widget.alarm,
    advance: widget.advance,
    hasNotes: widget.notes.trim().isNotEmpty,
    attachments: widget.attachments,
  );

  Future<void> _startVoiceConfirmation() async {
    if (_confirming || _closingReview || !mounted) return;
    FocusScope.of(context).unfocus();
    final draft = _currentDraft();
    final generation = ++_confirmationGeneration;
    setState(() {
      _confirming = true;
      _voiceStatus = 'Preparazione del riepilogo vocale…';
    });
    bool isCurrent() =>
        mounted && !_closingReview && generation == _confirmationGeneration;

    try {
      // One automatic retry only, and never retry a cancelled native session.
      for (var attempt = 0; attempt < 2; attempt++) {
        final response = await _confirmationChannel.invokeMethod<String>(
          'confirm',
          {
            'prompt': attempt == 0 ? _summary(draft) : 'Non ho compreso la risposta. Confermi l’inserimento? Rispondi sì oppure no.',
            'listen': draft.complete,
          },
        );
        if (!isCurrent()) return;
        final lifecycle = WidgetsBinding.instance.lifecycleState;
        if (response == null ||
            (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
          setState(() => _voiceStatus = 'Conferma vocale interrotta.');
          return;
        }
        if (!draft.complete) {
          setState(() => _voiceStatus = 'Completa i dati prima di confermare.');
          return;
        }
        final answer = interpretVoiceConfirmation(response);
        if (answer == VoiceConfirmationAnswer.yes ||
            answer == VoiceConfirmationAnswer.no) {
          // Native recognition and playback have already finished.
          setState(() => _confirming = false);
          await _finishReview(
            answer == VoiceConfirmationAnswer.yes
                ? _reviewResult(draft, true)
                : null,
          );
          return;
        }
        if (attempt == 0)
          setState(() => _voiceStatus = 'Risposta non chiara. Riprovo…');
      }
      if (isCurrent()) {
        setState(
          () => _voiceStatus =
              'Nessuna conferma riconosciuta. Riprova o conferma manualmente.',
        );
      }
    } on PlatformException catch (e) {
      if (isCurrent())
        setState(
          () => _voiceStatus =
              e.message ?? 'Conferma vocale non disponibile. Usa i pulsanti.',
        );
    } on MissingPluginException {
      if (isCurrent())
        setState(
          () =>
              _voiceStatus = 'Conferma vocale non disponibile. Usa i pulsanti.',
        );
    } finally {
      if (isCurrent()) setState(() => _confirming = false);
    }
  }

  Future<void> _interruptVoiceConfirmation() async {
    if (!_confirming || _closingReview) return;
    final generation = ++_confirmationGeneration;
    setState(() => _voiceStatus = 'Interruzione in corso…');
    try {
      await _confirmationChannel.invokeMethod<void>('cancel');
    } on PlatformException {
      // The old answer must remain invalid even if the native call fails.
    } on MissingPluginException {
      // No native session.
    } finally {
      if (mounted && !_closingReview && generation == _confirmationGeneration) {
        setState(() {
          _confirming = false;
          _voiceStatus = 'Conferma vocale interrotta.';
        });
      }
    }
  }

  Future<void> _finishReview(_VoiceReviewResult? result) async {
    if (_closingReview || !mounted) return;
    final wasConfirming = _confirming;
    ++_confirmationGeneration;
    setState(() => _closingReview = true);
    if (wasConfirming) {
      try {
        await _confirmationChannel.invokeMethod<void>('cancel');
      } on PlatformException {
        // Pending responses were invalidated above.
      } on MissingPluginException {}
    }
    if (mounted) Navigator.of(context).pop(result);
  }

  @override
  void dispose() {
    _confirmationGeneration++;
    _confirmationChannel.setMethodCallHandler(null);
    if (_confirming && !_closingReview) {
      unawaited(
        _confirmationChannel
            .invokeMethod<void>('cancel')
            .catchError((Object _) {}),
      );
    }
    _transcript.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = _currentDraft();
    final selectedImage = _imageForDraft(draft);
    final showImage =
        !widget.imageChosenByUser &&
        selectedImage != null &&
        widget.systemImages.any(
          (path) => AssetImageCatalog.normalizePath(path) == selectedImage,
        );
    final amount = draft.amount ?? widget.defaultAmount;
    final income = draft.isIncome ?? widget.defaultIncome;

    const blue = Color(0xFF1565C0);
    const heading = Color(0xFF0F2542);
    const muted = Color(0xFF64748B);

    Widget field(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: muted)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: heading,
          ),
        ),
      ],
    );
    final dateField = field(
      'Data di scadenza',
      draft.date == null
          ? 'Da indicare'
          : DateFormat('dd/MM/yyyy').format(draft.date!),
    );
    final timeField = field(
      'Orario',
      draft.hour == null || draft.minute == null
          ? 'Da indicare'
          : formatAttivitaTime(
              TimeOfDay(hour: draft.hour!, minute: draft.minute!),
            ),
    );
    final categoryField = field(
      'Categoria',
      draft.category ?? widget.defaultCategory,
    );
    final amountField = field(
      'Importo',
      amount == null
          ? 'Non indicato'
          : '€ ${amount.toStringAsFixed(2)} (${income ? 'entrata' : 'uscita'})',
    );
    Widget pair(Widget first, Widget second) => LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 280 ||
            MediaQuery.textScalerOf(context).scale(15) > 21) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [first, const SizedBox(height: 12), second],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 14),
            Expanded(child: second),
          ],
        );
      },
    );

    String advanceLabel(int? minutes) {
      if (minutes == null) return 'Disattivato';
      if (minutes % 1440 == 0) {
        final days = minutes ~/ 1440;
        return days == 1 ? '1 giorno' : '$days giorni';
      }
      if (minutes % 60 == 0) {
        final hours = minutes ~/ 60;
        return hours == 1 ? '1 ora' : '$hours ore';
      }
      return '$minutes min';
    }

    final cancel = OutlinedButton(
      onPressed: _closingReview ? null : () => _finishReview(null),
      style: OutlinedButton.styleFrom(
        foregroundColor: blue,
        minimumSize: const Size.fromHeight(44),
        side: const BorderSide(color: Color(0xFFADB9C9)),
      ),
      child: const Text('Annulla'),
    );
    final edit = OutlinedButton(
      key: const ValueKey('voice-edit-fields'),
      onPressed: _closingReview
          ? null
          : () => _finishReview(_reviewResult(draft, false)),
      style: OutlinedButton.styleFrom(
        foregroundColor: blue,
        minimumSize: const Size.fromHeight(44),
        side: const BorderSide(color: Color(0xFFADB9C9)),
      ),
      child: const Text('Modifica campi', textAlign: TextAlign.center),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_finishReview(null));
      },
      child: VoiceSheet(
        title: draft.complete
            ? 'Confermi la nuova attività?'
            : 'Completa i dati',
        onClose: _closingReview ? null : () => _finishReview(null),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF3FB),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  _confirming
                      ? Icons.record_voice_over
                      : Icons.volume_up_outlined,
                  color: blue,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _voiceStatus,
                    style: const TextStyle(color: heading, fontSize: 14),
                  ),
                ),
                IconButton(
                  tooltip: _confirming
                      ? 'Interrompi conferma vocale'
                      : 'Ripeti riepilogo vocale',
                  onPressed: _closingReview
                      ? null
                      : (_confirming
                            ? _interruptVoiceConfirmation
                            : _startVoiceConfirmation),
                  icon: Icon(
                    _confirming ? Icons.stop_circle_outlined : Icons.replay,
                    color: blue,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            readOnly: _confirming || _closingReview,
            controller: _transcript,
            key: const ValueKey('voice-transcript'),
            maxLines: 4,
            minLines: 2,
            onChanged: (_) => setState(
              () => _voiceStatus = 'Testo modificato. Ripeti il riepilogo o conferma manualmente.',
            ),
            style: const TextStyle(fontSize: 14, color: Color(0xFF334155)),
            decoration: InputDecoration(
              labelText: 'Testo riconosciuto (modificabile)',
              suffixIcon: const Icon(
                Icons.edit_outlined,
                size: 19,
                color: muted,
              ),
              alignLabelWithHint: true,
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFD2DBE6)),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (showImage) ...[
                Container(
                  width: 58,
                  height: 58,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: blue,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Image.asset(
                    selectedImage!,
                    fit: BoxFit.contain,
                    semanticLabel: 'Immagine proposta per l’attività',
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.alarm, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      draft.title.isEmpty ? 'Titolo mancante' : draft.title,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: heading,
                      ),
                    ),
                    if (showImage)
                      const Text(
                        'Immagine proposta automaticamente',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          pair(dateField, timeField),
          const SizedBox(height: 13),
          pair(categoryField, amountField),
          const SizedBox(height: 10),
          const Divider(color: Color(0xFFE6E9ED)),
          const SizedBox(height: 5),
          Text(
            'Ripetizione: ${widget.periodicity == 'Una tantum' ? 'Una tantum' : '${widget.periodicity} (${widget.occurrences} occorrenze)'}',
            style: const TextStyle(fontSize: 13, color: muted, height: 1.4),
          ),
          Text(
            'Sveglia: ${widget.alarm ? 'Attiva' : 'Disattivata'} · Preavviso: ${advanceLabel(widget.advance)}',
            style: const TextStyle(fontSize: 13, color: muted, height: 1.4),
          ),
          if (widget.notes.trim().isNotEmpty)
            Text(
              'Note: ${widget.notes}',
              style: const TextStyle(fontSize: 13, color: muted),
            ),
          if (widget.attachments > 0)
            Text(
              'Allegati: ${widget.attachments}',
              style: const TextStyle(fontSize: 13, color: muted),
            ),
          if (draft.issues.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3E0),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final issue in draft.issues)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        issue,
                        style: const TextStyle(color: Color(0xFF9A3412)),
                      ),
                    ),
                  const Text(
                    'Correggi il testo o completa i campi manualmente.',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          pair(cancel, edit),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const ValueKey('voice-confirm-save'),
            onPressed: draft.complete && !_closingReview
                ? () => _finishReview(_reviewResult(draft, true))
                : null,
            style: FilledButton.styleFrom(
              backgroundColor: blue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.check),
            label: const Text(
              'Conferma e salva',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
