import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'database_helper.dart';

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

  static const String _prefsKey = 'oneapp_custom_categories_v1';
  static const String _iconPrefix = 'oneapp_cat_icon_';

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

  static const List<String> _validImageExtensions = [
    '.png',
    '.jpg',
    '.jpeg',
    '.webp',
    '.gif',
  ];

  bool isAssetPath(String? path) {
    if (path == null || path.trim().isEmpty) return false;
    return path.replaceAll(r'\', '/').trim().startsWith('assets/');
  }

  String normalizePath(String path) => path.replaceAll(r'\', '/').trim();

  Future<List<String>> _loadAssetIcons() async {
    bool hasExt(String path) {
      final lower = path.toLowerCase();
      return _validImageExtensions.any((ext) => lower.endsWith(ext));
    }

    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      return manifest
          .listAssets()
          .map((e) => e.replaceAll(r'\', '/').trim())
          .where((e) => e.startsWith('assets/images/') && hasExt(e))
          .toSet()
          .toList()
        ..sort();
    } catch (_) {
      try {
        final raw = await rootBundle.loadString('AssetManifest.json');
        final Map<String, dynamic> decoded = json.decode(raw);
        return decoded.keys
            .map((e) => e.replaceAll(r'\', '/').trim())
            .where((e) => e.startsWith('assets/images/') && hasExt(e))
            .toSet()
            .toList()
          ..sort();
      } catch (_) {
        return [];
      }
    }
  }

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

  Future<Map<String, String>> getAllCategoryIcons() async {
    final cats = await getCategories();
    final map = <String, String>{};
    for (final c in cats) {
      final icon = await getCategoryIcon(c);
      if (icon != null && icon.isNotEmpty) {
        map[c.toLowerCase()] = icon;
      }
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
    if (oldClean.toLowerCase() != newClean.toLowerCase()) {
      final dup = current.any((c) => c.toLowerCase() == newClean.toLowerCase());
      if (dup) return false;

      final dbOk = await DatabaseHelper.instance.renameCategoriaDb(oldClean, newClean);
      if (!dbOk) return false;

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
    await prefs.remove('$_iconPrefix${clean.toLowerCase()}');
    await DatabaseHelper.instance.deleteCategoriaIfUnused(clean);
    return true;
  }

  Widget buildCategoryIconPreview(String? iconPath, {double size = 36}) {
    if (iconPath != null && iconPath.trim().isNotEmpty) {
      final clean = iconPath.trim();
      if (isAssetPath(clean)) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.asset(
            normalizePath(clean),
            width: size,
            height: size,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => Icon(Icons.folder, size: size * 0.7),
          ),
        );
      } else if (!kIsWeb && File(clean).existsSync()) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.file(
            File(clean),
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Icon(Icons.folder, size: size * 0.7),
          ),
        );
      }
    }
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: const Color(0xFFE3F2FD),
      child: Icon(Icons.folder_outlined, size: size * 0.55, color: const Color(0xFF1565C0)),
    );
  }

  Future<String?> _pickAssetIcon(BuildContext context, String? currentPath) async {
    final allAssets = await _loadAssetIcons();
    if (!context.mounted) return null;
    if (allAssets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nessuna icona trovata in assets/images/.')),
      );
      return null;
    }

    String query = '';
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? allAssets
              : allAssets.where((path) => path.toLowerCase().contains(q)).toList();
          final mq = MediaQuery.of(ctx);
          final gridHeight = math.max(160.0, math.min(320.0, (mq.size.height - mq.viewInsets.bottom) * 0.45));

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, mq.viewInsets.bottom + 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Scegli icona categoria (${filtered.length})',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Cerca icona...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setModalState(() => query = v),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: gridHeight,
                    child: GridView.builder(
                      itemCount: filtered.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                      itemBuilder: (_, i) {
                        final asset = filtered[i];
                        final selected = currentPath != null &&
                            normalizePath(currentPath) == normalizePath(asset);
                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => Navigator.pop(ctx, asset),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: selected ? const Color(0xFF1565C0) : Colors.grey.shade300,
                                width: selected ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                Expanded(
                                  child: Image.asset(asset, fit: BoxFit.contain),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  asset.split('/').last,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<String?> _pickGalleryIcon() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (picked == null) return null;
    if (kIsWeb) return picked.path;

    final docsDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docsDir.path, 'categorie_imgs'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final ext = p.extension(picked.path).isNotEmpty ? p.extension(picked.path) : '.png';
    final dest = p.join(dir.path, 'cat_${DateTime.now().millisecondsSinceEpoch}$ext');
    await File(picked.path).copy(dest);
    return dest;
  }

  Future<void> showAddCategoryDialog(
    BuildContext context, {
    ValueChanged<String>? onCreated,
  }) async {
    await _showCategoryEditorDialog(
      context,
      onSaved: (savedName) {
        if (onCreated != null) onCreated(savedName);
      },
    );
  }

  Future<void> showEditCategoryDialog(
    BuildContext context, {
    required String existingName,
    ValueChanged<String>? onUpdated,
  }) async {
    final existingIcon = await getCategoryIcon(existingName);
    if (!context.mounted) return;
    await _showCategoryEditorDialog(
      context,
      existingName: existingName,
      existingIcon: existingIcon,
      onSaved: (savedName) {
        if (onUpdated != null) onUpdated(savedName);
      },
    );
  }

  Future<void> _showCategoryEditorDialog(
    BuildContext context, {
    String? existingName,
    String? existingIcon,
    ValueChanged<String>? onSaved,
  }) async {
    final isEdit = existingName != null && existingName.trim().isNotEmpty;
    final ctrl = TextEditingController(text: existingName ?? '');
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
                          if (picked != null) {
                            setDialogState(() => selectedIcon = picked);
                          }
                        },
                        icon: const Icon(Icons.apps, size: 18),
                        label: const Text('Scegli icona app'),
                      ),
                      if (!kIsWeb)
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await _pickGalleryIcon();
                            if (picked != null) {
                              setDialogState(() => selectedIcon = picked);
                            }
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
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Annulla'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final newName = ctrl.text.trim();
                  if (newName.isEmpty) return;

                  if (isEdit) {
                    final ok = await updateCategory(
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
                    await addCategory(newName, iconPath: selectedIcon);
                  }

                  if (ctx.mounted) {
                    Navigator.of(ctx).pop(newName);
                  }
                },
                child: const Text('Salva'),
              ),
            ],
          );
        },
      ),
    );

    if (saved != null && saved.isNotEmpty && onSaved != null) {
      onSaved(saved);
    }
  }

  static const String _presetPromptAskedKey = 'oneapp_preset_50_categories_prompt_asked_v1';

  static final List<MapEntry<String, String>> preset50Categories = [
    MapEntry('Bancomat e Prelievi', 'assets/images/001_bancomat.png'),
    MapEntry('Carte di Credito', 'assets/images/002_carta_di_credito.png'),
    MapEntry('Portafoglio e Spese', 'assets/images/003_portafoglio.png'),
    MapEntry('Ricevute e Scontrini', 'assets/images/004_ricevuta.png'),
    MapEntry('Scadenze in Calendario', 'assets/images/005_calendario.png'),
    MapEntry('Contratti e Polizze', 'assets/images/006_contratto.png'),
    MapEntry('Passaporto e Documenti', 'assets/images/007_passaporto.png'),
    MapEntry('Email e Comunicazioni', 'assets/images/008_email.png'),
    MapEntry('Sicurezza e Assicurazioni', 'assets/images/009_scudo.png'),
    MapEntry('Risparmio e Monete', 'assets/images/010_monete.png'),
    MapEntry('Casa e Affitto', 'assets/images/011_casa.png'),
    MapEntry('Auto e Revisione', 'assets/images/012_auto.png'),
    MapEntry('Eventi e Stadio', 'assets/images/013_stadio.png'),
    MapEntry('Compleanni e Ricorrenze', 'assets/images/014_compleanno.png'),
    MapEntry('Animali Domestici', 'assets/images/015_animali.png'),
    MapEntry('Piscina e Nuoto', 'assets/images/016_nuoto.png'),
    MapEntry('Treni e Abbonamenti', 'assets/images/017_treno.png'),
    MapEntry('Voli e Viaggi Aerei', 'assets/images/018_aereo.png'),
    MapEntry('Appuntamenti e Luoghi', 'assets/images/019_posizione.png'),
    MapEntry('Itinerari e Mappe', 'assets/images/020_mappa.png'),
    MapEntry('Ristoranti e Cene', 'assets/images/021_ristorante.png'),
    MapEntry('Spesa Alimentare', 'assets/images/022_carrello.png'),
    MapEntry('Regali e Pensieri', 'assets/images/023_regalo.png'),
    MapEntry('Shopping e Acquisti', 'assets/images/024_shopping.png'),
    MapEntry('Caffè e Pause', 'assets/images/025_caffe.png'),
    MapEntry('Libri e Lettura', 'assets/images/026_libro.png'),
    MapEntry('Studio e Università', 'assets/images/027_laurea.png'),
    MapEntry('Fotografia e Ricordi', 'assets/images/028_fotocamera.png'),
    MapEntry('Musica e Audio', 'assets/images/029_cuffie.png'),
    MapEntry('Cinema e Spettacoli', 'assets/images/030_cinema.png'),
    MapEntry('Computer e Lavoro PC', 'assets/images/031_computer.png'),
    MapEntry('Telefono e Utenze Mobile', 'assets/images/032_smartphone.png'),
    MapEntry('Stampa e Pratiche', 'assets/images/033_stampante.png'),
    MapEntry('Internet e Fibra', 'assets/images/034_wi-fi.png'),
    MapEntry('Cloud e Backup', 'assets/images/035_cloud.png'),
    MapEntry('Profili e Pratiche Personali', 'assets/images/036_utente.png'),
    MapEntry('Famiglia e Gruppo', 'assets/images/037_gruppo.png'),
    MapEntry('Impostazioni e Manutenzione', 'assets/images/038_impostazioni.png'),
    MapEntry('Sicurezza e Accessi', 'assets/images/039_lucchetto.png'),
    MapEntry('Chiavi e Serrature', 'assets/images/040_chiave.png'),
    MapEntry('Documenti e Certificati', 'assets/images/041_documento.png'),
    MapEntry('Archivio e Cartelle', 'assets/images/042_cartella.png'),
    MapEntry('Checklist e Attività', 'assets/images/043_checklist.png'),
    MapEntry('Promemoria Orari', 'assets/images/044_orologio.png'),
    MapEntry('Avvisi e Notifiche', 'assets/images/045_notifiche.png'),
    MapEntry('Ricerche e Verifiche', 'assets/images/046_ricerca.png'),
    MapEntry('Chiamate e Appuntamenti Tel', 'assets/images/047_telefono.png'),
    MapEntry('Messaggi e Chat', 'assets/images/048_chat.png'),
    MapEntry('Salute e Primo Soccorso', 'assets/images/049_primo_soccorso.png'),
    MapEntry('Viaggi Internazionali', 'assets/images/050_globo.png')
  ];

  Future<bool> hasAskedPresetCategoriesPrompt() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_presetPromptAskedKey) ?? false;
  }

  Future<void> resetAllCategoriesStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final current = await getCategories();
    for (final c in current) {
      await prefs.remove('$_iconPrefix${c.toLowerCase()}');
    }
    for (final entry in preset50Categories) {
      await prefs.remove('$_iconPrefix${entry.key.toLowerCase()}');
    }
    await prefs.remove(_prefsKey);
    await prefs.remove(_presetPromptAskedKey);
    await getCategories();
  }

  Future<void> markPresetCategoriesPromptAsked() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_presetPromptAskedKey, true);
  }

  Future<int> addPreset50Categories() async {
    int added = 0;
    for (final entry in preset50Categories) {
      final ok = await addCategory(entry.key, iconPath: entry.value);
      await setCategoryIcon(entry.key, entry.value);
      if (ok) added++;
    }
    return added;
  }

  Future<PresetRemoveResult> removePreset50CategoriesIfUnused() async {
    final blockedBy = <String>[];
    for (final entry in preset50Categories) {
      final count = await countAssociatedActivities(entry.key);
      if (count > 0) {
        blockedBy.add('${entry.key} ($count)');
      }
    }
    if (blockedBy.isNotEmpty) {
      return PresetRemoveResult(blocked: true, blockedBy: blockedBy, removedCount: 0);
    }

    int removed = 0;
    for (final entry in preset50Categories) {
      final ok = await deleteCategory(entry.key);
      if (ok) removed++;
    }
    return PresetRemoveResult(blocked: false, blockedBy: const <String>[], removedCount: removed);
  }

  Future<void> showManageCategoriesDialog(
    BuildContext context, {
    VoidCallback? onChanged,
  }) async {
    final alreadyAsked = await hasAskedPresetCategoriesPrompt();
    if (!alreadyAsked && context.mounted) {
      await markPresetCategoriesPromptAsked();
      if (!context.mounted) return;
      final insertNow = await showDialog<bool>(
        context: context,
        builder: (promptCtx) => AlertDialog(
          title: const Text('50 categorie predefinite'),
          content: const Text(
            'Vuoi inserire subito 50 categorie di reminder con relative icone nel database per averle già pronte all\'uso? Potrai rimuoverle in blocco in seguito se non hanno attività associate.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(promptCtx).pop(false),
              child: const Text('No, grazie'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(promptCtx).pop(true),
              child: const Text('Inserisci 50'),
            ),
          ],
        ),
      );
      if (insertNow == true) {
        await addPreset50Categories();
        if (onChanged != null) onChanged();
      }
      if (!context.mounted) return;
    }

    Future<void> confermaciEInserisci50(BuildContext hostCtx, StateSetter setDialogState) async {
      final ok = await showDialog<bool>(
        context: hostCtx,
        builder: (cCtx) => AlertDialog(
          title: const Text('Inserisci 50 categorie'),
          content: const Text(
            'Confermi di voler aggiungere 50 categorie predefinite con icone al database? Le categorie già presenti non verranno duplicate.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(cCtx).pop(false),
              child: const Text('Annulla'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(cCtx).pop(true),
              child: const Text('Inserisci'),
            ),
          ],
        ),
      );
      if (ok != true || !hostCtx.mounted) return;
      final added = await addPreset50Categories();
      if (onChanged != null) onChanged();
      setDialogState(() {});
      if (!hostCtx.mounted) return;
      ScaffoldMessenger.of(hostCtx).showSnackBar(
        SnackBar(content: Text('Aggiunte $added categorie predefinite.')),
      );
    }

    Future<void> confermaciERimuovi50(BuildContext hostCtx, StateSetter setDialogState) async {
      final ok = await showDialog<bool>(
        context: hostCtx,
        builder: (cCtx) => AlertDialog(
          title: const Text('Rimuovi 50 categorie'),
          content: const Text(
            'Vuoi rimuovere tutte le 50 categorie predefinite? L\'operazione è consentita solo se nessuna di esse ha attività associate.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(cCtx).pop(false),
              child: const Text('Annulla'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(cCtx).pop(true),
              child: const Text('Rimuovi'),
            ),
          ],
        ),
      );
      if (ok != true || !hostCtx.mounted) return;
      final res = await removePreset50CategoriesIfUnused();
      if (res.blocked) {
        if (!hostCtx.mounted) return;
        await showDialog<void>(
          context: hostCtx,
          builder: (errCtx) => AlertDialog(
            title: const Text('Rimozione bloccata'),
            content: Text(
              'Impossibile rimuovere le 50 categorie perché risultano già attività associate a: ${res.blockedBy.take(5).join(', ')}${res.blockedBy.length > 5 ? '...' : ''}.',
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
      if (onChanged != null) onChanged();
      setDialogState(() {});
      if (!hostCtx.mounted) return;
      ScaffoldMessenger.of(hostCtx).showSnackBar(
        SnackBar(content: Text('Rimosse ${res.removedCount} categorie predefinite.')),
      );
    }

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
                  width: 400,
                  height: 360,
                  child: cats.isEmpty
                      ? const Center(child: Text('Nessuna categoria presente'))
                      : ListView.separated(
                          itemCount: cats.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, idx) {
                            final catName = cats[idx];
                            return FutureBuilder<List<dynamic>>(
                              future: Future.wait([
                                countAssociatedActivities(catName),
                                getCategoryIcon(catName),
                              ]),
                              builder: (context, metaSnap) {
                                final count = (metaSnap.data?[0] as int?) ?? 0;
                                final catIcon = metaSnap.data?[1] as String?;
                                return ListTile(
                                  leading: buildCategoryIconPreview(catIcon, size: 36),
                                  title: Text(catName),
                                  subtitle: Text(
                                    count == 0
                                        ? 'Nessuna attività associata'
                                        : '$count attività associate',
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () async {
                                    await showCategoryDetailDialog(
                                      ctx,
                                      categoryName: catName,
                                      associatedCount: count,
                                      onChanged: () {
                                        if (onChanged != null) onChanged();
                                        setDialogState(() {});
                                      },
                                    );
                                  },
                                );
                              },
                            );
                          },
                        ),
                ),
                actions: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    alignment: WrapAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () => confermaciEInserisci50(ctx, setDialogState),
                        icon: const Icon(Icons.playlist_add, size: 18),
                        label: const Text('+50 Categorie'),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: Colors.red),
                        onPressed: () => confermaciERimuovi50(ctx, setDialogState),
                        icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                        label: const Text('Rimuovi 50'),
                      ),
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
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Nuova'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Chiudi'),
                      ),
                    ],
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Future<void> showCategoryDetailDialog(
    BuildContext context, {
    required String categoryName,
    required int associatedCount,
    VoidCallback? onChanged,
  }) async {
    final existingIcon = await getCategoryIcon(categoryName);
    if (!context.mounted) return;

    final nameCtrl = TextEditingController(text: categoryName);
    String? selectedIcon = existingIcon;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDetailState) {
          final hasIcon = selectedIcon != null && selectedIcon!.trim().isNotEmpty;
          return AlertDialog(
            title: Text('Dettaglio Categoria'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Nome categoria',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    associatedCount == 0
                        ? 'Attività associate: nessuna'
                        : 'Attività associate: $associatedCount',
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
                              const Text(
                                'Icona associata',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                              Text(
                                hasIcon
                                    ? selectedIcon!.split('/').last
                                    : 'Nessuna icona associata',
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
                          if (picked != null) {
                            setDetailState(() => selectedIcon = picked);
                          }
                        },
                        icon: const Icon(Icons.apps, size: 18),
                        label: const Text('Scegli icona app'),
                      ),
                      if (!kIsWeb)
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await _pickGalleryIcon();
                            if (picked != null) {
                              setDetailState(() => selectedIcon = picked);
                            }
                          },
                          icon: const Icon(Icons.photo_library_outlined, size: 18),
                          label: const Text('Galleria'),
                        ),
                    ],
                  ),
                  const Divider(height: 24),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.redAccent),
                    ),
                    onPressed: () async {
                      if (associatedCount > 0) {
                        if (!ctx.mounted) return;
                        await showDialog<void>(
                          context: ctx,
                          builder: (errCtx) => AlertDialog(
                            title: const Text('Eliminazione non consentita'),
                            content: Text(
                              'La categoria "$categoryName" ha $associatedCount attività associate e non può essere eliminata. Riassegna o rimuovi prima quelle attività.',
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
                            'Vuoi davvero eliminare la categoria "$categoryName"?',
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
                        final ok = await deleteCategory(categoryName);
                        if (!ok && ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Impossibile eliminare "$categoryName": ha attività associate.',
                              ),
                            ),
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
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Annulla'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final newName = nameCtrl.text.trim();
                  if (newName.isEmpty) return;

                  final ok = await updateCategory(
                    categoryName,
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
  }
}
