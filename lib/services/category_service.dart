import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'database_helper.dart';

class CategoryService {
  CategoryService._();
  static final CategoryService instance = CategoryService._();

  static const _prefsKey = 'oneapp_categories_v1';
  List<String> _memCategories = [];
  bool _useMemoryFallback = false;

  Future<List<String>> getCategories() async {
    if (_useMemoryFallback) {
      return List<String>.from(_memCategories);
    }
    try {
      final prefs = await SharedPreferences.getInstance().timeout(const Duration(seconds: 4));
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) {
        _memCategories = [];
        return [];
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) return List<String>.from(_memCategories);
      final list = decoded
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      _memCategories = List<String>.from(list);
      return list;
    } catch (_) {
      _useMemoryFallback = true;
      return List<String>.from(_memCategories);
    }
  }

  Future<bool> addCategory(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return false;
    final current = await getCategories();
    final exists = current.any((c) => c.toLowerCase() == clean.toLowerCase());
    if (exists) return true;
    current.add(clean);
    _memCategories = List<String>.from(current);
    if (_useMemoryFallback) return true;
    try {
      final prefs = await SharedPreferences.getInstance().timeout(const Duration(seconds: 4));
      await prefs.setString(_prefsKey, jsonEncode(current));
    } catch (_) {
      _useMemoryFallback = true;
    }
    return true;
  }

  Future<int> countLinkedActivities(String categoryName) async {
    final clean = categoryName.trim().toLowerCase();
    if (clean.isEmpty) return 0;
    final scadenze = await DatabaseHelper.instance.getAllScadenze();
    return scadenze.where((s) => s.categoria.trim().toLowerCase() == clean).length;
  }

  Future<String> deleteCategoryIfUnused(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return 'Nome categoria non valido.';
    final linked = await countLinkedActivities(clean);
    if (linked > 0) {
      return 'Impossibile eliminare "$clean": ci sono $linked attività/scadenze collegate.';
    }
    final current = await getCategories();
    current.removeWhere((c) => c.toLowerCase() == clean.toLowerCase());
    _memCategories = List<String>.from(current);
    if (!_useMemoryFallback) {
      try {
        final prefs = await SharedPreferences.getInstance().timeout(const Duration(seconds: 4));
        await prefs.setString(_prefsKey, jsonEncode(current));
      } catch (_) {
        _useMemoryFallback = true;
      }
    }
    return 'Categoria "$clean" eliminata.';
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
          decoration: const InputDecoration(
            labelText: 'Nome / descrizione categoria',
            hintText: 'Es. Luce, Affitto, Auto...',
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
              final t = ctrl.text.trim();
              if (t.isNotEmpty) {
                Navigator.of(ctx).pop(t);
              }
            },
            child: const Text('Aggiungi'),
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
    final cats = await getCategories();
    final counts = <String, int>{};
    for (final c in cats) {
      counts[c] = await countLinkedActivities(c);
    }
    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        var localCats = List<String>.from(cats);
        var localCounts = Map<String, int>.from(counts);

        return StatefulBuilder(
          builder: (stCtx, setDlgState) {
            Future<void> refreshInside() async {
              final nextCats = await getCategories();
              final nextCounts = <String, int>{};
              for (final c in nextCats) {
                nextCounts[c] = await countLinkedActivities(c);
              }
              setDlgState(() {
                localCats = nextCats;
                localCounts = nextCounts;
              });
              if (onChanged != null) onChanged();
            }

            return AlertDialog(
              title: const Text('Gestisci Categorie'),
              content: SizedBox(
                width: double.maxFinite,
                child: localCats.isEmpty
                    ? const Text('Nessuna categoria presente. Creane una per iniziare.')
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: localCats.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final cat = localCats[idx];
                          final used = localCounts[cat] ?? 0;
                          final canDelete = used == 0;
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(cat, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              used == 0
                                  ? 'Nessuna attività collegata (eliminabile)'
                                  : '$used attività/scadenze collegate',
                            ),
                            trailing: IconButton(
                              icon: Icon(
                                Icons.delete_outline,
                                color: canDelete ? Colors.red : Colors.grey,
                              ),
                              tooltip: canDelete
                                  ? 'Elimina categoria'
                                  : 'Non eliminabile: ci sono attività collegate',
                              onPressed: () async {
                                final msg = await deleteCategoryIfUnused(cat);
                                await refreshInside();
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(content: Text(msg)),
                                  );
                                }
                              },
                            ),
                          );
                        },
                      ),
              ),
              actions: [
                TextButton.icon(
                  onPressed: () async {
                    await showAddCategoryDialog(
                      ctx,
                      onCreated: (_) async => refreshInside(),
                    );
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Nuova'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Chiudi'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
