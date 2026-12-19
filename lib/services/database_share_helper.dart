import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class DatabaseShareHelper {
  DatabaseShareHelper._();
  static final DatabaseShareHelper instance = DatabaseShareHelper._();

  static const String _dbName = 'ainapp_scadenze.db';

  Future<File?> resolveDatabaseFile() async {
    if (kIsWeb) return null;
    final docsDir = await getApplicationDocumentsDirectory();
    final candidates = <File>[
      File(p.join(docsDir.path, _dbName)),
      File(p.join(docsDir.path, 'Ainapp', _dbName)),
    ];
    for (final f in candidates) {
      if (await f.exists()) {
        return f;
      }
    }
    return candidates.first;
  }

  Future<File> esportaCopiaDatabase({String prefix = 'ainapp_scadenze'}) async {
    final src = await resolveDatabaseFile();
    if (src == null || !await src.exists()) {
      throw const FileSystemException('File database non trovato', _dbName);
    }
    final docsDir = await getApplicationDocumentsDirectory();
    final exportDir = Directory(p.join(docsDir.path, 'esportazioni_db'));
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final destPath = p.join(exportDir.path, '${prefix}_$stamp.db');
    return src.copy(destPath);
  }

  Future<File> inviaDatabasePrimaDiImportare(BuildContext context) async {
    if (kIsWeb) {
      throw UnsupportedError('Operazione non supportata su Web.');
    }
    final exportedFile = await esportaCopiaDatabase(prefix: 'backup_pre_import');
    if (!context.mounted) return exportedFile;
    await _condividiDatabase(
      context,
      exportedFile,
      subjectPrefix: 'Backup Database Ainapp prima di importazione',
      bodyText:
          "In allegato il backup automatico del database attuale di Ainapp eseguito prima dell'importazione.",
    );
    return exportedFile;
  }

  Future<File?> selezionaFileDatabase(BuildContext context) async {
    if (kIsWeb) {
      throw UnsupportedError('Selezione file .db non supportata su Web.');
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: false,
      withData: true,
    );

    if (result == null || result.files.isEmpty) return null;
    final picked = result.files.single;
    final ext = p.extension(picked.name).toLowerCase();
    if (ext != '.db' && ext != '.sqlite' && ext != '.sqlite3') {
      throw const FormatException('Seleziona un file database valido (.db, .sqlite, .sqlite3).');
    }

    if (picked.path != null && picked.path!.isNotEmpty) {
      final f = File(picked.path!);
      if (await f.exists()) return f;
    }

    if (picked.bytes != null && picked.bytes!.isNotEmpty) {
      final docsDir = await getApplicationDocumentsDirectory();
      final tempDir = Directory(p.join(docsDir.path, 'importazioni_tmp'));
      if (!await tempDir.exists()) {
        await tempDir.create(recursive: true);
      }
      final tmpFile = File(p.join(tempDir.path, 'import_${DateTime.now().millisecondsSinceEpoch}_${picked.name}'));
      await tmpFile.writeAsBytes(picked.bytes!, flush: true);
      return tmpFile;
    }

    return null;
  }

  Future<void> mostraOpzioniInvioDatabase(BuildContext context) async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Condivisione file database non supportata su Web.')),
      );
      return;
    }

    File exportedFile;
    try {
      exportedFile = await esportaCopiaDatabase();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Errore durante la preparazione del database: $e')),
      );
      return;
    }

    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        final fileName = p.basename(exportedFile.path);

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Invia / Allega Database',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'File pronto: $fileName',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(height: 14),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFE3F2FD),
                    child: Icon(Icons.share, color: Color(0xFF1565C0)),
                  ),
                  title: const Text('Invia / Condividi file (Email, WhatsApp, Drive...)'),
                  subtitle: const Text("Allega direttamente il file database all'app scelta"),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _condividiDatabase(context, exportedFile);
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFFF8E1),
                    child: Icon(Icons.copy, color: Color(0xFFF57C00)),
                  ),
                  title: const Text('Copia percorso file'),
                  subtitle: Text(exportedFile.path, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await Clipboard.setData(ClipboardData(text: exportedFile.path));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Percorso del file database copiato.')),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _condividiDatabase(
    BuildContext context,
    File file, {
    String subjectPrefix = 'Backup Database Ainapp',
    String? bodyText,
  }) async {
    try {
      final fileName = p.basename(file.path);
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null ? (box.localToGlobal(Offset.zero) & box.size) : null;

      await Share.shareXFiles(
        [XFile(file.path, name: fileName, mimeType: 'application/octet-stream')],
        subject: '$subjectPrefix ($fileName)',
        text: bodyText ?? 'In allegato il file di backup del database Ainapp ($fileName).',
        sharePositionOrigin: origin,
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Errore durante la condivisione: $e')),
      );
    }
  }
}
