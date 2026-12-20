import 'dart:convert';
import 'package:flutter/services.dart';

class AssetImageCatalog {
  AssetImageCatalog._();

  static Future<List<String>>? _pending;

  static String normalizePath(String path) => path.replaceAll(r'\', '/').trim();

  static bool isAssetPath(String? path) =>
      path != null && normalizePath(path).startsWith('assets/');

  static Future<List<String>> load({bool includeGif = false}) async {
    final paths = await (_pending ??= _read());
    if (paths.isEmpty) _pending = null;
    const extensions = ['.png', '.jpg', '.jpeg', '.webp'];
    return paths.where((path) {
      final lower = path.toLowerCase();
      return extensions.any(lower.endsWith) || (includeGif && lower.endsWith('.gif'));
    }).toList();
  }

  static Future<List<String>> _read() async {
    Iterable<String> assets;
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      assets = manifest.listAssets();
    } catch (_) {
      try {
        final raw = await rootBundle.loadString('AssetManifest.json');
        assets = (json.decode(raw) as Map<String, dynamic>).keys;
      } catch (_) {
        return [];
      }
    }
    return assets.map(normalizePath)
        .where((path) => path.startsWith('assets/images/'))
        .toSet().toList()..sort();
  }
}
