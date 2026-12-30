part of 'category_dialogs.dart';

mixin _CategoryEditor on _CategoryDialogsBase {
  @override
  Future<void> showAddCategoryDialog(
    BuildContext context, {
    ValueChanged<String>? onCreated,
  }) async {
    await _showCategoryEditorDialog(context, onSaved: onCreated);
  }

  @override
  Future<void> showEditCategoryDialog(
    BuildContext context, {
    required String existingName,
    ValueChanged<String>? onUpdated,
  }) async {
    final existingIcon = await service.getCategoryIcon(existingName);
    if (!context.mounted) return;
    await _showCategoryEditorDialog(
      context,
      existingName: existingName,
      existingIcon: existingIcon,
      onSaved: onUpdated,
    );
  }

  @override
  Future<void> _showCategoryEditorDialog(
    BuildContext context, {
    String? existingName,
    String? existingIcon,
    ValueChanged<String>? onSaved,
  }) async {
    final isEdit = existingName != null && existingName.trim().isNotEmpty;
    final ctrl = TextEditingController(text: existingName ?? '');
    final description = isEdit ? await service.getDescription(existingName!) : '';
    if (!context.mounted) { ctrl.dispose(); return; }
    final descCtrl = TextEditingController(text: description);
    String? selectedIcon = existingIcon;

    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(isEdit ? 'Modifica Categoria' : 'Nuova Categoria'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: ctrl,
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Nome categoria',
                      hintText: 'Es. Palestra, Assicurazione, Scuola...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Descrizione (facoltativa)', border: OutlineInputBorder())),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      children: [
                        buildCategoryIconPreview(selectedIcon, size: 42),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Icona categoria',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                              Text(
                                selectedIcon != null && selectedIcon!.isNotEmpty
                                    ? selectedIcon!.split('/').last
                                    : 'Nessuna icona associata',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5, color: Colors.black54),
                              ),
                            ],
                          ),
                        ),
                        if (selectedIcon != null && selectedIcon!.isNotEmpty)
                          IconButton(
                            tooltip: 'Rimuovi icona',
                            icon: const Icon(Icons.close, size: 18, color: Colors.red),
                            onPressed: () => setDialogState(() => selectedIcon = null),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await _pickAssetIcon(ctx, selectedIcon);
                          if (picked != null) setDialogState(() => selectedIcon = picked);
                        },
                        icon: const Icon(Icons.apps, size: 18),
                        label: const Text('Scegli icona app'),
                      ),
                      if (!kIsWeb)
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await _pickGalleryIcon();
                            if (picked != null) setDialogState(() => selectedIcon = picked);
                          },
                          icon: const Icon(Icons.photo_library_outlined, size: 18),
                          label: const Text('Galleria'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Annulla')),
              ElevatedButton(
                onPressed: () async {
                  final newName = ctrl.text.trim();
                  if (newName.isEmpty) return;

                  if (isEdit) {
                    final ok = await service.updateCategory(
                      existingName,
                      newName,
                      iconPath: selectedIcon,
                      updateIcon: true,
                    );
                    if (!ok) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text('Esiste già una categoria "$newName".')),
                        );
                      }
                      return;
                    }
                  } else {
                    await service.addCategory(newName, iconPath: selectedIcon);
                  }

                  await service.setDescription(newName, descCtrl.text);
                  if (ctx.mounted) Navigator.of(ctx).pop(newName);
                },
                child: const Text('Salva'),
              ),
            ],
          );
        },
      ),
    );

    ctrl.dispose();
    descCtrl.dispose();
    if (saved != null && saved.isNotEmpty && onSaved != null) {
      onSaved(saved);
    }
  }
}
