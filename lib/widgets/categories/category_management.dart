part of 'category_dialogs.dart';

mixin _CategoryManagement on _CategoryDialogsBase {
  @override
  Future<void> showManageCategoriesDialog(
    BuildContext context, {
    VoidCallback? onChanged,
    bool asPage = false,
  }) async {
    final content = _CategoryManagementBody(
      dialogs: this,
      onChanged: onChanged,
    );
    if (asPage) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: const OneAppTopHeader(
              titleText: 'Categorie',
              showSettings: false,
            ),
            body: content,
          ),
        ),
      );
    } else {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        // A vertically draggable sheet can compete with a category drag.
        enableDrag: false,
        showDragHandle: false,
        builder: (ctx) => FractionallySizedBox(
          heightFactor: .9,
          child: Column(children: [
            ListTile(
              title: const Text('Categorie',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              trailing: IconButton(
                tooltip: 'Chiudi',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
            Expanded(child: content),
          ]),
        ),
      );
    }
  }
}

class _CategoryManagementBody extends StatefulWidget {
  final _CategoryDialogsBase dialogs;
  final VoidCallback? onChanged;
  const _CategoryManagementBody({required this.dialogs, this.onChanged});
  @override
  State<_CategoryManagementBody> createState() =>
      _CategoryManagementBodyState();
}

class _CategoryManagementBodyState extends State<_CategoryManagementBody> {
  CategoryService get service => widget.dialogs.service;
  List<String> _categories = [];
  Set<String> _neverUsed = {};
  Map<String, int> _counts = {};
  Map<String, String> _icons = {};
  String _mode = 'manual';
  bool _busy = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final cats = await service.getCategories();
      final mode = await service.getSortMode();
      final icons = await service.getAllCategoryIcons(categories: cats);
      final unused = await service.neverUsedCategories();
      final counts = <String, int>{};
      for (final cat in cats) {
        counts[cat] = await service.countAssociatedActivities(cat);
      }
      if (!mounted) return;
      setState(() {
        _categories = cats;
        _mode = mode;
        _icons = icons;
        _neverUsed = unused.toSet();
        _counts = counts;
        _error = null;
        _busy = false;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = 'Caricamento non riuscito.';
          _busy = false;
        });
    }
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await work();
      widget.onChanged?.call();
    } catch (_) {
      if (mounted) _toast('Operazione non riuscita.');
    } finally {
      if (mounted) await _load();
    }
  }

  void _toast(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _confirm(
    String title,
    String detail,
    String action, {
    bool danger = false,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: Text(detail)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              style: danger
                  ? FilledButton.styleFrom(backgroundColor: Colors.red.shade700)
                  : null,
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _clean() async {
    final names = _categories.where(_neverUsed.contains).toList();
    if (names.isEmpty ||
        !await _confirm(
          'Eliminare le categorie mai utilizzate?',
          'Saranno eliminate ${names.length} categorie: ${names.join(', ')}. Le categorie già utilizzate e quelle senza uno storico verificabile saranno mantenute.',
          'Elimina',
          danger: true,
        ) ||
        !mounted) return;
    await _run(() async {
      final count = await service.deleteNeverUsedCategories(names);
      _toast('Eliminate $count categorie.');
    });
  }

  Future<void> _reorder(int oldIndex, int newIndex) async {
    if (_busy || oldIndex == newIndex) return;
    if (oldIndex < 0 ||
        oldIndex >= _categories.length ||
        newIndex < 0 ||
        newIndex >= _categories.length) return;
    final previous = _categories;
    final previousMode = _mode;
    final ordered = reorderCategoryItems(previous, oldIndex, newIndex);
    setState(() {
      _categories = ordered;
      _mode = 'manual';
      _busy = true;
    });
    try {
      await service.saveManualOrder(ordered);
      if (!mounted) return;
      widget.onChanged?.call();
      _toast('Ordine salvato.');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _categories = previous;
        _mode = previousMode;
      });
      _toast('Ordine non salvato. Riprova.');
      // Reload the actual persisted order in case a category changed elsewhere.
      await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Ordina per',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DropdownButton<String>(
                    value: _mode,
                    items: const [
                      DropdownMenuItem(value: 'manual', child: Text('Manuale')),
                      DropdownMenuItem(value: 'az', child: Text('Nome A–Z')),
                      DropdownMenuItem(value: 'za', child: Text('Nome Z–A')),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) {
                            if (v != null) _run(() => service.setSortMode(v));
                          },
                  ),
                ],
              ),
              const Text(
                'Tieni premuta la maniglia e trascina la categoria. L’ordine diventa Manuale.',
                style: TextStyle(fontSize: 13, color: Colors.blueGrey),
              ),
              const SizedBox(height: 8),
              if (_busy) const LinearProgressIndicator(),
              Expanded(
                child: _error != null
                    ? Center(
                        child: TextButton(
                          onPressed: _load,
                          child: Text('$_error Riprova'),
                        ),
                      )
                    : _categories.isEmpty
                        ? const Center(child: Text('Nessuna categoria'))
                        : ReorderableListView.builder(
                            buildDefaultDragHandles: false,
                            itemCount: _categories.length,
                            onReorderItem: _reorder,
                            proxyDecorator: (child, index, animation) =>
                                Material(
                              elevation: 5,
                              borderRadius: BorderRadius.circular(12),
                              shadowColor: Colors.blueGrey,
                              child: child,
                            ),
                            itemBuilder: (_, i) {
                              final name = _categories[i];
                              final count = _counts[name] ?? 0;
                              return Card(
                                key: ValueKey('category-$name'),
                                elevation: 0,
                                clipBehavior: Clip.antiAlias,
                                child: Row(
                                  children: [
                                    // The row tap cannot compete for the handle's
                                    // pointer gesture; the two hit regions are siblings.
                                    Expanded(
                                      child: InkWell(
                                        onTap: _busy
                                            ? null
                                            : () => _run(
                                                  () => widget.dialogs
                                                      .showCategoryDetailDialog(
                                                    context,
                                                    categoryName: name,
                                                    associatedCount: count,
                                                    onChanged: widget.onChanged,
                                                  ),
                                                ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 12),
                                          child: Row(children: [
                                            widget.dialogs
                                                .buildCategoryIconPreview(
                                              _icons[name.toLowerCase()],
                                              size: 38,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                                child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(name,
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600)),
                                                const SizedBox(height: 4),
                                                Text(
                                                  count > 0
                                                      ? '$count attività associate'
                                                      : _neverUsed
                                                              .contains(name)
                                                          ? 'Mai utilizzata'
                                                          : 'Nessuna attività attuale',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall,
                                                ),
                                              ],
                                            )),
                                          ]),
                                        ),
                                      ),
                                    ),
                                    ReorderableDragStartListener(
                                      key: ValueKey('category-drag-$name'),
                                      index: i,
                                      enabled: !_busy,
                                      child: Semantics(
                                        label: 'Trascina $name per riordinare',
                                        child: Container(
                                          width: 56,
                                          height: 62,
                                          color: Colors.transparent,
                                          alignment: Alignment.center,
                                          child: Icon(
                                            Icons.drag_handle,
                                            size: 27,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(
                        () => widget.dialogs.showAddCategoryDialog(context)),
                icon: const Icon(Icons.add),
                label: const Text('Nuova categoria'),
              ),
              OutlinedButton.icon(
                onPressed: _busy || _neverUsed.isEmpty ? null : _clean,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                ),
                icon: const Icon(Icons.delete_sweep_outlined),
                label: Text('Elimina mai utilizzate (${_neverUsed.length})'),
              ),
              Wrap(
                alignment: WrapAlignment.spaceEvenly,
                children: [
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            if (await _confirm(
                                  'Aggiungi 10 categorie',
                                  'Aggiungere le categorie essenziali senza duplicati?',
                                  'Aggiungi',
                                ) &&
                                mounted)
                              await _run(() async {
                                await service.addPreset10Categories();
                              });
                          },
                    child: const Text('Aggiungi 10'),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            if (await _confirm(
                                  'Rimuovi 10 categorie',
                                  'Rimuovere le categorie essenziali senza attività associate?',
                                  'Rimuovi',
                                  danger: true,
                                ) &&
                                mounted)
                              await _run(() async {
                                final result = await service
                                    .removePreset10CategoriesIfUnused();
                                _toast(
                                  result.blocked
                                      ? 'Rimozione bloccata: attività associate.'
                                      : 'Rimosse ${result.removedCount} categorie.',
                                );
                              });
                          },
                    child: const Text('Rimuovi 10'),
                  ),
                ],
              ),
              const Text(
                'Le categorie precedenti a questo aggiornamento senza storico verificabile sono escluse dalla pulizia automatica.',
                style: TextStyle(fontSize: 11, color: Colors.blueGrey),
              ),
            ],
          ),
        ),
      );
}
