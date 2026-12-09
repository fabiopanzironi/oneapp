import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AllegatoAttivitaHelper {
  AllegatoAttivitaHelper._();

  static const List<String> estensioniConsentite = [
    'pdf',
    'png',
    'jpg',
    'jpeg',
    'doc',
    'docx',
    'xls',
    'xlsx',
    'txt',
    'html',
    'htm',
  ];

  static Future<String?> scegliESalvaAllegato({BuildContext? context}) async {
    if (kIsWeb) {
      throw UnsupportedError(
        'La selezione file locali su Web non è disponibile senza file_picker.',
      );
    }

    if (context != null && context.mounted) {
      final scelta = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: Colors.white,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.image_outlined),
                title: const Text('Seleziona immagine / scansione (PNG / JPG)'),
                onTap: () => Navigator.pop(ctx, 'image'),
              ),
              ListTile(
                leading: const Icon(Icons.folder_open),
                title: const Text('Sfoglia file dalla cartella documenti/download'),
                onTap: () => Navigator.pop(ctx, 'browse'),
              ),
            ],
          ),
        ),
      );

      if (scelta == null) return null;

      if (scelta == 'image') {
        final picker = ImagePicker();
        final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 100);
        if (picked == null) return null;
        return _copiaInCartellaAllegati(File(picked.path), p.basename(picked.path));
      }
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final searchDirs = <Directory>[
      Directory(p.join(docsDir.path, 'allegati_attivita')),
      docsDir,
    ];
    if (Platform.isWindows) {
      final userProfile = Platform.environment['USERPROFILE'];
      if (userProfile != null && userProfile.isNotEmpty) {
        searchDirs.addAll([
          Directory(p.join(userProfile, 'Downloads')),
          Directory(p.join(userProfile, 'Documents')),
          Directory(p.join(userProfile, 'Desktop')),
        ]);
      }
    }

    final candidati = <File>[];
    for (final dir in searchDirs) {
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final ext = p.extension(entity.path).replaceAll('.', '').toLowerCase();
        if (estensioniConsentite.contains(ext)) {
          candidati.add(entity);
        }
      }
    }

    candidati.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    final recenti = candidati.take(25).toList();

    if (context == null || !context.mounted) {
      if (recenti.isEmpty) return null;
      return _copiaInCartellaAllegati(recenti.first, p.basename(recenti.first.path));
    }

    final fileScelto = await showDialog<File>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Seleziona file da allegare'),
        content: SizedBox(
          width: 420,
          height: 320,
          child: recenti.isEmpty
              ? const Center(
                  child: Text(
                    'Nessun file compatibile trovato in Documenti, Download o Desktop.\n'
                    'Puoi usare "Seleziona immagine / scansione (PNG / JPG)".',
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView.builder(
                  itemCount: recenti.length,
                  itemBuilder: (_, i) {
                    final f = recenti[i];
                    final nome = p.basename(f.path);
                    return ListTile(
                      leading: const Icon(Icons.insert_drive_file_outlined),
                      title: Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        p.dirname(f.path),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                      onTap: () => Navigator.pop(ctx, f),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
        ],
      ),
    );

    if (fileScelto == null) return null;
    return _copiaInCartellaAllegati(fileScelto, p.basename(fileScelto.path));
  }

  static Future<String> _copiaInCartellaAllegati(File srcFile, String originalName) async {
    final ext = p.extension(originalName).replaceAll('.', '').toLowerCase();
    if (!estensioniConsentite.contains(ext)) {
      throw FormatException(
        'Formato non supportato (.$ext). Ammessi: PDF, PNG, JPG, Word, Excel, TXT, HTML.',
      );
    }
    final docsDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docsDir.path, 'allegati_attivita'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final safeBase = p
        .basenameWithoutExtension(originalName)
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final destPath = p.join(
      dir.path,
      '${DateTime.now().millisecondsSinceEpoch}_$safeBase.$ext',
    );
    await srcFile.copy(destPath);
    return destPath;
  }
}
