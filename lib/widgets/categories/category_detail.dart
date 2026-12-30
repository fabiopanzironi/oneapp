part of 'category_dialogs.dart';

mixin _CategoryDetail on _CategoryDialogsBase {
  @override
  Future<void> showCategoryDetailDialog(
    BuildContext context, {
    required String categoryName,
    required int associatedCount,
    VoidCallback? onChanged,
  }) async {
    final existingIcon = await service.getCategoryIcon(categoryName);
    final description = await service.getDescription(categoryName);
    if (!context.mounted) return;

    final nameCtrl = TextEditingController(text: categoryName);
    String? selectedIcon = existingIcon;
    final descCtrl = TextEditingController(text: description);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDetailState) {
          final hasIcon = selectedIcon != null && selectedIcon!.trim().isNotEmpty;
          return AlertDialog(
            title: const Text('Dettaglio Categoria'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Nome categoria', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Descrizione (facoltativa)', border: OutlineInputBorder())),
                  const SizedBox(height: 12),
                  Text(
                    associatedCount == 0 ? 'Attività associate: nessuna' : 'Attività associate: $associatedCount',
                    style: const TextStyle(fontSize: 12.5, color: Colors.black54),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      children: [
                        buildCategoryIconPreview(selectedIcon, size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Icona associata', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                              Text(
                                hasIcon ? selectedIcon!.split('/').last : 'Nessuna icona associata',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5, color: Colors.black54),
                              ),
                            ],
                          ),
                        ),
                        if (hasIcon)
                          IconButton(
                            tooltip: 'Rimuovi icona',
                            icon: const Icon(Icons.close, size: 18, color: Colors.red),
                            onPressed: () => setDetailState(() => selectedIcon = null),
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
                          if (picked != null) setDetailState(() => selectedIcon = picked);
                        },
                        icon: const Icon(Icons.apps, size: 18),
                        label: const Text('Scegli icona app'),
                      ),
                      if (!kIsWeb)
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await _pickGalleryIcon();
                            if (picked != null) setDetailState(() => selectedIcon = picked);
                          },
                          icon: const Icon(Icons.photo_library_outlined, size: 18),
                          label: const Text('Galleria'),
                        ),
                    ],
                  ),
                  const Divider(height: 24),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: const BorderSide(color: Colors.redAccent)),
                    onPressed: () async {
                      if (associatedCount > 0) {
                        if (!ctx.mounted) return;
                        await showDialog<void>(
                          context: ctx,
                          builder: (errCtx) => AlertDialog(
                            title: const Text('Eliminazione non consentita'),
                            content: Text(
                              'La categoria "$categoryName" ha $associatedCount attività associate e non può essere eliminata.',
                            ),
                            actions: [
                              ElevatedButton(onPressed: () => Navigator.of(errCtx).pop(), child: const Text('OK')),
                            ],
                          ),
                        );
                        return;
                      }

                      if (!ctx.mounted) return;
                      final conferma = await showDialog<bool>(
                        context: ctx,
                        builder: (confCtx) => AlertDialog(
                          title: const Text('Conferma eliminazione'),
                          content: Text('Vuoi davvero eliminare la categoria "$categoryName"?'),
                          actions: [
                            TextButton(onPressed: () => Navigator.of(confCtx).pop(false), child: const Text('Annulla')),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                              onPressed: () => Navigator.of(confCtx).pop(true),
                              child: const Text('Elimina'),
                            ),
                          ],
                        ),
                      );

                      if (conferma == true) {
                        final ok = await service.deleteCategory(categoryName);
                        if (!ok && ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text('Impossibile eliminare "$categoryName": ha attività associate.')),
                          );
                        } else {
                          if (onChanged != null) onChanged();
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        }
                      }
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Elimina categoria'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Annulla')),
              ElevatedButton(
                onPressed: () async {
                  final newName = nameCtrl.text.trim();
                  if (newName.isEmpty) return;

                  final ok = await service.updateCategory(categoryName, newName, iconPath: selectedIcon, updateIcon: true);
                  if (!ok) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text('Esiste già una categoria "$newName".')),
                      );
                    }
                    return;
                  }

                  await service.setDescription(newName, descCtrl.text);
                  if (onChanged != null) onChanged();
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                child: const Text('Salva'),
              ),
            ],
          );
        },
      ),
    );
    nameCtrl.dispose();
    descCtrl.dispose();
  }
}
