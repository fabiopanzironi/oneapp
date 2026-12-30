import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

/// Explicit local export or system chooser. Never shares automatically.
class CardFileActions {
  static bool isPdf(String? path) =>
      path != null && p.extension(path).toLowerCase() == '.pdf';

  static String mimeType(String path) => switch (p.extension(path).toLowerCase()) {
    '.pdf' => 'application/pdf',
    '.png' => 'image/png',
    '.webp' => 'image/webp',
    '.jpg' || '.jpeg' => 'image/jpeg',
    '.heic' => 'image/heic',
    _ => 'application/octet-stream',
  };

  static String exportName(String title, String path) {
    var name = title.trim().replaceAll(RegExp(r'[^a-zA-Z0-9À-ÿ _.-]'), '_');
    if (name.length > 80) name = name.substring(0, 80);
    if (name.isEmpty || name == '.' || name == '..') name = 'ainapp';
    final ext = p.extension(path).toLowerCase();
    return name.toLowerCase().endsWith(ext) ? name : '$name$ext';
  }

  static Future<void> run(BuildContext context, {
    required File? file, required String title, required bool share,
  }) async {
    if (kIsWeb) return;
    void message(String text) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
    try {
      if (file == null || !await file.exists()) {
        message('File non trovato.');
        return;
      }
      final name = exportName(title, file.path);
      if (share) {
        await Share.shareXFiles([XFile(file.path, mimeType: mimeType(file.path))],
          subject: title, fileNameOverrides: [name]);
        // The system chooser reports the handoff, not actual delivery.
        return;
      }
      if (await file.length() > 50 * 1024 * 1024) {
        message('File troppo grande per il salvataggio (massimo 50 MB).');
        return;
      }
      final bytes = await file.readAsBytes();
      final destination = await FilePicker.platform.saveFile(
        dialogTitle: 'Salva file', fileName: name,
        bytes: Platform.isAndroid || Platform.isIOS ? bytes : null,
      );
      if (destination == null) return;
      if (!Platform.isAndroid && !Platform.isIOS) {
        await File(destination).writeAsBytes(bytes, flush: true);
      }
      message('File salvato.');
    } catch (_) {
      message(share ? 'Condivisione non riuscita.' : 'Salvataggio non riuscito.');
    }
  }
}
