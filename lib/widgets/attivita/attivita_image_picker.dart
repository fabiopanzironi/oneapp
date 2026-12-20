import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../app/app_colors.dart';
import '../../services/assets/asset_image_catalog.dart';

export 'attivita_image_badge.dart';

class AttivitaImagePicker {
  final String? imagePath;
  final double maxImageSize;
  final ValueChanged<String?> onChanged;
  final ImagePicker _picker = ImagePicker();

  AttivitaImagePicker({
    required this.imagePath,
    required this.maxImageSize,
    required this.onChanged,
  });

  Future<void> _selezionaImmagine(BuildContext context, ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: maxImageSize,
        maxHeight: maxImageSize,
        imageQuality: 85,
      );
      if (picked == null) return;

      String savedPath = picked.path;
      if (!kIsWeb) {
        final docsDir = await getApplicationDocumentsDirectory();
        final imgDir = Directory(p.join(docsDir.path, 'scadenze_imgs'));
        if (!await imgDir.exists()) {
          await imgDir.create(recursive: true);
        }
        final ext = p.extension(picked.path).isNotEmpty ? p.extension(picked.path) : '.jpg';
        final dest = p.join(imgDir.path, 'scad_${DateTime.now().millisecondsSinceEpoch}$ext');
        await File(picked.path).copy(dest);
        savedPath = dest;
      }

      if (!context.mounted) return;
      onChanged(savedPath);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Impossibile caricare l'immagine: $e")),
      );
    }
  }

  Future<void> _mostraPickerAssetsImages(BuildContext context) async {
    try {
      final allAssets = await AssetImageCatalog.load();
      if (!context.mounted) return;

      if (allAssets.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nessuna immagine trovata in assets/images/. Controlla pubspec.yaml.'),
          ),
        );
        return;
      }

      String query = '';
      final selected = await showModalBottomSheet<String>(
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
            final availableHeight = mq.size.height - mq.viewInsets.bottom;
            final gridHeight = math.max(160.0, math.min(340.0, availableHeight * 0.45));

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 16,
                  bottom: mq.viewInsets.bottom + 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Seleziona da assets/images (${filtered.length})',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Cerca nome file...',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (val) => setModalState(() => query = val),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: gridHeight,
                      child: filtered.isEmpty
                          ? const Center(child: Text('Nessuna icona corrispondente'))
                          : GridView.builder(
                              itemCount: filtered.length,
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 4,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                              ),
                              itemBuilder: (_, index) {
                                final assetPath = filtered[index];
                                final isSelected = AssetImageCatalog.isAssetPath(imagePath) &&
                                    AssetImageCatalog.normalizePath(imagePath!) == AssetImageCatalog.normalizePath(assetPath);
                                return InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () => Navigator.pop(ctx, assetPath),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? kAppPrimary.withValues(alpha: 0.08)
                                          : Colors.grey.shade50,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isSelected ? kAppPrimary : Colors.grey.shade300,
                                        width: isSelected ? 2 : 1,
                                      ),
                                    ),
                                    padding: const EdgeInsets.all(6),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: Image.asset(
                                            assetPath,
                                            fit: BoxFit.contain,
                                            cacheWidth: 160,
                                            errorBuilder: (_, __, ___) => const Icon(
                                              Icons.image_not_supported_outlined,
                                              size: 22,
                                              color: Colors.grey,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          assetPath.split('/').last,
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

      if (selected != null && context.mounted) {
        onChanged(selected);
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Errore caricamento icone: $e')),
      );
    }
  }

  void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!kIsWeb)
              ListTile(
                leading: const Icon(Icons.camera_alt, color: kAppPrimary),
                title: const Text('Scatta foto'),
                onTap: () {
                  Navigator.pop(ctx);
                  _selezionaImmagine(context, ImageSource.camera);
                },
              ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: kAppPrimary),
              title: const Text('Scegli da galleria'),
              onTap: () {
                Navigator.pop(ctx);
                _selezionaImmagine(context, ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.collections_outlined, color: kAppPrimary),
              title: const Text('Scegli da assets/images'),
              onTap: () {
                Navigator.pop(ctx);
                _mostraPickerAssetsImages(context);
              },
            ),
            if (imagePath != null && imagePath!.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: kAppDanger),
                title: const Text('Rimuovi immagine'),
                onTap: () {
                  Navigator.pop(ctx);
                  onChanged(null);
                },
              ),
          ],
        ),
      ),
    );
  }

}
