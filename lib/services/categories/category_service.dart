import '../assets/asset_image_catalog.dart';
import '../../widgets/categories/category_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/database_helper.dart';

class PresetRemoveResult {
  final bool blocked;
  final List<String> blockedBy;
  final int removedCount;

  const PresetRemoveResult({
    required this.blocked,
    required this.blockedBy,
    required this.removedCount,
  });
}

class CategoryService {
  CategoryService._();
  static final CategoryService instance = CategoryService._();

  final Map<String,String> _renamed = {};
  String resolveRenamed(String oldName) {
    var result=oldName;final seen=<String>{};
    while(seen.add(result.toLowerCase()) && _renamed.containsKey(result.toLowerCase())) {result=_renamed[result.toLowerCase()]!;}
    return result;
  }

  static const String _prefsKey = 'oneapp_custom_categories_v1';
  static const String _iconPrefix = 'oneapp_cat_icon_';

  static const List<MapEntry<String, String>> preset10Categories = [
    MapEntry('Condominio', 'assets/images/011_casa.png'),
    MapEntry('Gas', 'assets/images/004_ricevuta.png'),
    MapEntry('Luce', 'assets/images/003_portafoglio.png'),
    MapEntry('Telefono', 'assets/images/032_smartphone.png'),
    MapEntry('Affitto', 'assets/images/006_contratto.png'),
    MapEntry('Assicurazioni', 'assets/images/009_scudo.png'),
    MapEntry('Tasse e Imposte', 'assets/images/041_documento.png'),
    MapEntry('Auto e Trasporti', 'assets/images/012_auto.png'),
    MapEntry('Salute e Spese Mediche', 'assets/images/049_primo_soccorso.png'),
    MapEntry('Altro', 'assets/images/042_cartella.png'),
  ];

  bool isAssetPath(String? path) => AssetImageCatalog.isAssetPath(path);
  String normalizePath(String path) => AssetImageCatalog.normalizePath(path);

  Future<List<String>> getCategories() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_prefsKey);
    final dbCats = await DatabaseHelper.instance.getCategorieDb();

    final combined = <String>{};
    void addCleanNames(Iterable<String> names) {
      for (final name in names) {
        final clean = name.trim();
        if (clean.isNotEmpty) combined.add(clean);
      }
    }
    addCleanNames(saved ?? const <String>[]);
    addCleanNames(dbCats);
    return combined.toList();
  }

  Future<String?> getCategoryIcon(String categoryName) async {
    final clean = categoryName.trim();
    if (clean.isEmpty) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedIcon = prefs.getString('$_iconPrefix${clean.toLowerCase()}');
      if (savedIcon != null && savedIcon.trim().isNotEmpty) {
        return savedIcon.trim();
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, String>> getAllCategoryIcons({Iterable<String>? categories}) async {
    final cats = categories ?? await getCategories();
    final map = <String, String>{};
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final c in cats) {
        final key = c.trim().toLowerCase();
        if (key.isEmpty) continue;
        final rawIcon = prefs.get('$_iconPrefix$key');
        if (rawIcon is String && rawIcon.trim().isNotEmpty) {
          map[key] = rawIcon.trim();
        }
      }
    } catch (_) {
      // Un valore non disponibile non deve bloccare la visualizzazione delle categorie.
    }
    return map;
  }

  Future<void> setCategoryIcon(String categoryName, String? iconPath) async {
    final clean = categoryName.trim();
    if (clean.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final key = '$_iconPrefix${clean.toLowerCase()}';
    if (iconPath == null || iconPath.trim().isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, iconPath.trim());
    }
  }

  Future<bool> addCategory(String rawName, {String? iconPath}) async {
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
    if (iconPath != null) {
      await setCategoryIcon(name, iconPath);
    }
    return true;
  }

  Future<String> getDescription(String name) => DatabaseHelper.instance.getCategoryDescription(name);
  Future<void> setDescription(String name, String description) => DatabaseHelper.instance.setCategoryDescription(name, description);

  Future<bool> updateCategory(
    String oldName,
    String rawNewName, {
    String? iconPath,
    bool updateIcon = true,
  }) async {
    final oldClean = oldName.trim();
    final newClean = rawNewName.trim();
    if (oldClean.isEmpty || newClean.isEmpty) return false;

    final current = await getCategories();
    if (oldClean != newClean) {
      final dup = current.any((c) => c.toLowerCase() != oldClean.toLowerCase() && c.toLowerCase() == newClean.toLowerCase());
      if (dup) return false;

      final dbOk = await DatabaseHelper.instance.renameCategoriaDb(oldClean, newClean);
      if (!dbOk) return false;
      _renamed[oldClean.toLowerCase()] = newClean;

      final idx = current.indexWhere((c) => c.toLowerCase() == oldClean.toLowerCase());
      if (idx >= 0) {
        current[idx] = newClean;
      } else {
        current.add(newClean);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, current);

      final prevIcon = await getCategoryIcon(oldClean);
      await prefs.remove('$_iconPrefix${oldClean.toLowerCase()}');
      if (updateIcon) {
        await setCategoryIcon(newClean, iconPath);
      } else if (prevIcon != null) {
        await setCategoryIcon(newClean, prevIcon);
      }
    } else if (updateIcon) {
      await setCategoryIcon(newClean, iconPath);
    }

    return true;
  }

  Future<int> countAssociatedActivities(String categoryName) =>
      DatabaseHelper.instance.countAttivitaByCategoria(categoryName);

  Future<bool> deleteCategory(String categoryName) async {
    final clean = categoryName.trim();
    if (clean.isEmpty) return false;
    final count = await countAssociatedActivities(clean);
    if (count > 0) return false;

    final current = await getCategories();
    current.removeWhere((c) => c.toLowerCase() == clean.toLowerCase());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, current);
    await prefs.remove('$_iconPrefix${clean.toLowerCase()}');
    await DatabaseHelper.instance.deleteCategoriaIfUnused(clean);
    return true;
  }

  CategoryDialogs get _dialogs => CategoryDialogs(this);

  Widget buildCategoryIconPreview(String? iconPath, {double size = 36}) =>
      _dialogs.buildCategoryIconPreview(iconPath, size: size);

  Future<void> showAddCategoryDialog(BuildContext context, {ValueChanged<String>? onCreated}) =>
      _dialogs.showAddCategoryDialog(context, onCreated: onCreated);

  Future<void> showEditCategoryDialog(BuildContext context, {required String existingName, ValueChanged<String>? onUpdated}) =>
      _dialogs.showEditCategoryDialog(context, existingName: existingName, onUpdated: onUpdated);

  Future<int> addPreset10Categories() async {
    int added = 0;
    for (final entry in preset10Categories) {
      final ok = await addCategory(entry.key, iconPath: entry.value);
      if (ok) added++;
    }
    return added;
  }

  Future<PresetRemoveResult> removePreset10CategoriesIfUnused() async {
    final blockedBy = <String>[];
    for (final entry in preset10Categories) {
      final count = await countAssociatedActivities(entry.key);
      if (count > 0) blockedBy.add('${entry.key} ($count)');
    }
    if (blockedBy.isNotEmpty) {
      return PresetRemoveResult(blocked: true, blockedBy: blockedBy, removedCount: 0);
    }

    int removed = 0;
    for (final entry in preset10Categories) {
      final ok = await deleteCategory(entry.key);
      if (ok) removed++;
    }
    return PresetRemoveResult(blocked: false, blockedBy: const <String>[], removedCount: removed);
  }

  Future<void> showManageCategoriesDialog(BuildContext context, {VoidCallback? onChanged, bool asPage = false}) =>
      _dialogs.showManageCategoriesDialog(context, onChanged: onChanged, asPage: asPage);

  Future<void> showCategoryDetailDialog(BuildContext context, {required String categoryName, required int associatedCount, VoidCallback? onChanged}) =>
      _dialogs.showCategoryDetailDialog(context, categoryName: categoryName, associatedCount: associatedCount, onChanged: onChanged);

  Future<void> resetAllCategoriesStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.contains('categor') || k.contains('preset_10_categories')).toList();
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (_) {}
    await getCategories();
  }
}
