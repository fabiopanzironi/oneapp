import 'package:flutter/services.dart';
class AssetImageCatalog {
  const AssetImageCatalog._();
  static String normalizePath(String path) => path.trim().replaceAll('\\', '/');
  static bool isAssetPath(String? path) => path != null && normalizePath(path).startsWith('assets/');
  static Future<List<String>> load({bool includeGif = false}) async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final valid = RegExp(includeGif ? r'\.(?:png|jpg|jpeg|webp|gif|bmp)$' : r'\.(?:png|jpg|jpeg|webp|bmp)$', caseSensitive: false);
    return manifest.listAssets().where((name) => name.startsWith('assets/images/') && valid.hasMatch(name)).toList()..sort();
  }
}
