import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class ActivityMaps {
  ActivityMaps._();

  static Uri? uriFor(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) return null;
    final pair = RegExp(r'^([+-]?\d+(?:\.\d+)?)\s*[,;]\s*([+-]?\d+(?:\.\d+)?)$')
        .firstMatch(text);
    if (pair != null) {
      final lat = double.tryParse(pair.group(1)!);
      final lng = double.tryParse(pair.group(2)!);
      if (lat == null || lng == null || !lat.isFinite || !lng.isFinite ||
          lat.abs() > 90 || lng.abs() > 180) return null;
      return Uri.https('www.google.com', '/maps/search/',
          {'api': '1', 'query': '$lat,$lng'});
    }
    final uri = Uri.tryParse(text);
    if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty ||
        uri.hasPort) return null;
    final host = uri.host.toLowerCase();
    final path = uri.path;
    if ((host == 'maps.app.goo.gl' || host == 'goo.gl' && path.startsWith('/maps/')) &&
        path.length > 1) return uri;
    const hosts = {'google.com','www.google.com','maps.google.com',
      'google.it','www.google.it','maps.google.it'};
    if (hosts.contains(host) &&
        (host.startsWith('maps.') || path == '/maps' || path.startsWith('/maps/'))) {
      return uri;
    }
    return null;
  }

  static String? validate(String? value) =>
      (value?.trim().isEmpty ?? true) || uriFor(value) != null
          ? null : 'Inserisci coordinate valide o un link Google Maps.';

  static Future<void> open(BuildContext context, String? raw) async {
    final uri = uriFor(raw);
    if (uri != null && !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      // Prefer Google Maps itself rather than a browser or another map app.
      try {
        final coordinates = uri.host == 'www.google.com' &&
            uri.path == '/maps/search/' ? uri.queryParameters['query'] : null;
        final nativeUri = coordinates != null &&
            RegExp(r'^-?\d+(\.\d+)?,-?\d+(\.\d+)?$').hasMatch(coordinates)
            ? 'geo:$coordinates?q=$coordinates' : uri.toString();
        final opened = await const MethodChannel('ainapp/activity_maps')
            .invokeMethod<bool>('open', nativeUri);
        if (opened == true) return;
      } on PlatformException {
        // Maps is not installed or cannot handle this URL.
      } on MissingPluginException {
        // Fallback also works on older native builds.
      }
    }
    try {
      if (uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossibile aprire Google Maps.')),
      );
    }
  }
}
