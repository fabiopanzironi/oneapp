import 'package:flutter/services.dart';

/// All bundled icons, with stable paths for existing activities and categories.
class AssetImageCatalog {
  const AssetImageCatalog._();
  static String normalizePath(String path) => path.trim().replaceAll('\\', '/');
  static bool isAssetPath(String? path) =>
      path != null && normalizePath(path).startsWith('assets/images/');

  static Future<List<String>> load({bool includeGif = false}) async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final extensions = includeGif
        ? const ['.png', '.jpg', '.jpeg', '.webp', '.gif']
        : const ['.png', '.jpg', '.jpeg', '.webp'];
    return manifest
        .listAssets()
        .where(
          (path) =>
              isAssetPath(path) &&
              extensions.any((ext) => path.toLowerCase().endsWith(ext)),
        )
        .toList()
      ..sort();
  }
}
