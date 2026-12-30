part of 'category_dialogs.dart';

mixin _CategoryManagement on _CategoryDialogsBase {
  @override
  Future<void> showManageCategoriesDialog(
    BuildContext context, {
    VoidCallback? onChanged,
    bool asPage = false,
  }) async {
    const navyPrimary = Color(0xFF0A397A);
    const softSlate = Color(0xFFE6ECF4);
    const mutedText = Color(0xFF6B7280);

    Future<void> confermaciEInserisci10(BuildContext hostCtx, StateSetter setSheetState) async {
      final ok = await showDialog<bool>(
        context: hostCtx,
        builder: (cCtx) => AlertDialog(
          title: const Text('Aggiungi 10 categorie'),
          content: const Text(
            'Confermi di voler aggiungere le 10 categorie essenziali con icone? Le categorie già presenti non verranno duplicate.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(cCtx).pop(false), child: const Text('Annulla')),
            ElevatedButton(onPressed: () => Navigator.of(cCtx).pop(true), child: const Text('Aggiungi')),
          ],
        ),
      );
      if (ok != true || !hostCtx.mounted) return;
      final added = await service.addPreset10Categories();
      if (onChanged != null) onChanged();
      setSheetState(() {});
      if (!hostCtx.mounted) return;
      ScaffoldMessenger.of(hostCtx).showSnackBar(
        SnackBar(content: Text('Aggiunte $added categorie essenziali.')),
      );
    }

    Future<void> confermaciERimuovi10(BuildContext hostCtx, StateSetter setSheetState) async {
      final ok = await showDialog<bool>(
        context: hostCtx,
        builder: (cCtx) => AlertDialog(
          title: const Text('Rimuovi 10 categorie'),
          content: const Text(
            "Vuoi rimuovere le 10 categorie essenziali? L'operazione è consentita solo se nessuna di esse ha attività associate.",
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(cCtx).pop(false), child: const Text('Annulla')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
              onPressed: () => Navigator.of(cCtx).pop(true),
              child: const Text('Rimuovi'),
            ),
          ],
        ),
      );
      if (ok != true || !hostCtx.mounted) return;
      final res = await service.removePreset10CategoriesIfUnused();
      if (res.blocked) {
        if (!hostCtx.mounted) return;
        await showDialog<void>(
          context: hostCtx,
          builder: (errCtx) => AlertDialog(
            title: const Text('Rimozione bloccata'),
            content: Text(
              'Impossibile rimuovere le categorie perché risultano già attività associate a: ${res.blockedBy.take(5).join(', ')}${res.blockedBy.length > 5 ? '...' : ''}.',
            ),
            actions: [
              ElevatedButton(onPressed: () => Navigator.of(errCtx).pop(), child: const Text('OK')),
            ],
          ),
        );
        return;
      }
      if (onChanged != null) onChanged();
      setSheetState(() {});
      if (!hostCtx.mounted) return;
      ScaffoldMessenger.of(hostCtx).showSnackBar(
        SnackBar(content: Text('Rimosse ${res.removedCount} categorie.')),
      );
    }

    Widget content(BuildContext ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return FutureBuilder<List<String>>(
            future: service.getCategories(),
            builder: (context, snapshot) {
              final cats = snapshot.data ?? const <String>[];
              final isEmpty = cats.isEmpty;

              return SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!asPage) Center(
                        child: Container(
                          width: 44,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFF9CA3AF),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (!asPage) Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Gestisci categorie',
                              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: Color(0xFF111827)),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Chiudi',
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: const Icon(Icons.close, color: Color(0xFF1F2937)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (isEmpty) ...[
                        const SizedBox(height: 12),
                        Center(
                          child: Container(
                            width: 78,
                            height: 78,
                            decoration: BoxDecoration(color: softSlate, borderRadius: BorderRadius.circular(20)),
                            child: const Icon(Icons.folder_outlined, size: 40, color: Color(0xFF64748B)),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Nessuna categoria',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w500, color: Color(0xFF1F2937)),
                        ),
                        const SizedBox(height: 22),
                      ] else ...[
                        ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.42),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: cats.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (_, idx) {
                              final catName = cats[idx];
                              return FutureBuilder<List<dynamic>>(
                                future: Future.wait([
                                  service.countAssociatedActivities(catName),
                                  service.getCategoryIcon(catName),
                                ]),
                                builder: (context, metaSnap) {
                                  final count = (metaSnap.data?[0] as int?) ?? 0;
                                  final catIcon = metaSnap.data?[1] as String?;
                                  return ListTile(
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                    leading: buildCategoryIconPreview(catIcon, size: 36),
                                    title: Text(catName, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    subtitle: Text(
                                      count == 0 ? 'Nessuna attività associata' : '$count attività associate',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () async {
                                      await showCategoryDetailDialog(
                                        ctx,
                                        categoryName: catName,
                                        associatedCount: count,
                                        onChanged: () {
                                          if (onChanged != null) onChanged();
                                          setSheetState(() {});
                                        },
                                      );
                                    },
                                  );
                                },
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: navyPrimary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () async {
                            await showAddCategoryDialog(
                              ctx,
                              onCreated: (_) {
                                if (onChanged != null) onChanged();
                                setSheetState(() {});
                              },
                            );
                          },
                          icon: const Icon(Icons.add, size: 20),
                          label: const Text('Nuova categoria', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: navyPrimary,
                            side: const BorderSide(color: navyPrimary, width: 1.4),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => confermaciEInserisci10(ctx, setSheetState),
                          icon: const Icon(Icons.playlist_add, size: 20),
                          label: const Text('Aggiungi 10 categorie', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: cats.isEmpty ? mutedText.withValues(alpha: 0.65) : mutedText,
                        ),
                        onPressed: () => confermaciERimuovi10(ctx, setSheetState),
                        icon: const Icon(Icons.delete_outline, size: 19),
                        label: const Text('Rimuovi 10', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    if (asPage) {
      await Navigator.of(context).push<void>(MaterialPageRoute(builder: (ctx) =>
        Scaffold(
          appBar: const OneAppTopHeader(titleText: 'Categorie', showSettings: false),
          body: SingleChildScrollView(child: content(ctx)),
        )));
    } else {
      await showModalBottomSheet<void>(
        context: context, isScrollControlled: true, backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        builder: content,
      );
    }
  }
}
