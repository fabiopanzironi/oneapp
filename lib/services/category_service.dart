import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'database_helper.dart';

class CategoryService {
  CategoryService._();
  static final CategoryService instance = CategoryService._();

  static const String _prefsKey = 'oneapp_custom_categories_v1';

  static const List<String> _defaultCategories = [
    'Bollette',
    'Casa',
    'Abbonamenti',
    'Auto e Moto',
    'Salute',
    'Lavoro',
    'Fisco',
    'Altro',
  ];

  Future<List<String>> getCategories() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_prefsKey);
    final dbCats = await DatabaseHelper.instance.getCategorieDb();

    final Set<String> combined = {};
    if (saved == null) {
      combined.addAll(_defaultCategories);
    } else {
      for (final item in saved) {
        final clean = item.trim();
        if (clean.isNotEmpty) combined.add(clean);
      }
    }
    combined.addAll(dbCats);

    final list = combined.toList();
    if (saved == null) {
      await prefs.setStringList(_prefsKey, list);
    }
    return list;
  }

  Future<bool> addCategory(String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty) return false;
    final current = await getCategories();
    final exists = current.any((c) => c.toLowerCase() == name.toLowerCase());
    if (!exists) {
      current.add(name);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, current);
    }
    await DatabaseHelper.instance.insertCategoriaDb(name);
    return true;
  }

  Future<int> countAssociatedActivities(String categoryName) async {
    return DatabaseHelper.instance.countAttivitaByCategoria(categoryName);
  }

  Future<bool> deleteCategory(String categoryName) async {
    final clean = categoryName.trim();
    if (clean.isEmpty) return false;
    final count = await countAssociatedActivities(clean);
    if (count > 0) {
      return false;
    }

    final current = await getCategories();
    current.removeWhere((c) => c.toLowerCase() == clean.toLowerCase());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, current);
    await DatabaseHelper.instance.deleteCategoriaIfUnused(clean);
    return true;
  }

  Future<void> showAddCategoryDialog(
    BuildContext context, {
    ValueChanged<String>? onCreated,
  }) async {
    final ctrl = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuova Categoria'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Nome categoria',
            hintText: 'Es. Palestra, Assicurazione, Scuola...',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (val) {
            if (val.trim().isNotEmpty) {
              Navigator.of(ctx).pop(val.trim());
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Annulla'),
          ),
          ElevatedButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                Navigator.of(ctx).pop(ctrl.text.trim());
              }
            },
            child: const Text('Salva'),
          ),
        ],
      ),
    );

    if (created != null && created.isNotEmpty) {
      await addCategory(created);
      if (onCreated != null) {
        onCreated(created);
      }
    }
  }

  Future<void> showManageCategoriesDialog(
    BuildContext context, {
    VoidCallback? onChanged,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return FutureBuilder<List<String>>(
            future: getCategories(),
            builder: (context, snapshot) {
              final cats = snapshot.data ?? [];
              return AlertDialog(
                title: const Text('Gestisci Categorie'),
                content: SizedBox(
                  width: 380,
                  height: 320,
                  child: cats.isEmpty
                      ? const Center(child: Text('Nessuna categoria presente'))
                      : ListView.separated(
                          itemCount: cats.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, idx) {
                            final catName = cats[idx];
                            return FutureBuilder<int>(
                              future: countAssociatedActivities(catName),
                              builder: (context, countSnap) {
                                final count = countSnap.data ?? 0;
                                return ListTile(
                                  title: Text(catName),
                                  subtitle: Text(
                                    count == 0
                                        ? 'Nessuna attività associata'
                                        : '$count attività associate',
                                  ),
                                  trailing: IconButton(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: count > 0 ? Colors.grey : Colors.red,
                                    ),
                                    onPressed: () async {
                                      if (count > 0) {
                                        if (!ctx.mounted) return;
                                        await showDialog<void>(
                                          context: ctx,
                                          builder: (errCtx) => AlertDialog(
                                            title: const Text('Eliminazione non consentita'),
                                            content: Text(
                                              'La categoria "$catName" ha $count attività associate e non può essere eliminata. Riassegna o rimuovi prima quelle attività.',
                                            ),
                                            actions: [
                                              ElevatedButton(
                                                onPressed: () => Navigator.of(errCtx).pop(),
                                                child: const Text('OK'),
                                              ),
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
                                          content: Text(
                                            'Vuoi davvero eliminare la categoria "$catName"?',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.of(confCtx).pop(false),
                                              child: const Text('Annulla'),
                                            ),
                                            ElevatedButton(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: Colors.red,
                                                foregroundColor: Colors.white,
                                              ),
                                              onPressed: () => Navigator.of(confCtx).pop(true),
                                              child: const Text('Elimina'),
                                            ),
                                          ],
                                        ),
                                      );

                                      if (conferma == true) {
                                        final ok = await deleteCategory(catName);
                                        if (!ok && ctx.mounted) {
                                          ScaffoldMessenger.of(ctx).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Impossibile eliminare "$catName": ha attività associate.',
                                              ),
                                            ),
                                          );
                                        } else {
                                          if (onChanged != null) onChanged();
                                          setDialogState(() {});
                                        }
                                      }
                                    },
                                  ),
                                );
                              },
                            );
                          },
                        ),
                ),
                actions: [
                  TextButton.icon(
                    onPressed: () async {
                      await showAddCategoryDialog(
                        ctx,
                        onCreated: (_) {
                          if (onChanged != null) onChanged();
                          setDialogState(() {});
                        },
                      );
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Nuova'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Chiudi'),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
