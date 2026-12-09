import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

class DatabaseShareHelper {
  DatabaseShareHelper._();
  static final DatabaseShareHelper instance = DatabaseShareHelper._();

  static const String _dbName = 'oneapp_scadenze.db';

  Future<File?> resolveDatabaseFile() async {
    if (kIsWeb) return null;
    final docsDir = await getApplicationDocumentsDirectory();
    final candidates = <File>[
      File(p.join(docsDir.path, _dbName)),
      File(p.join(docsDir.path, 'OneApp', _dbName)),
    ];
    for (final f in candidates) {
      if (await f.exists()) {
        return f;
      }
    }
    return candidates.first;
  }

  Future<File> esportaCopiaDatabase() async {
    final src = await resolveDatabaseFile();
    if (src == null || !await src.exists()) {
      throw FileSystemException('File database non trovato', _dbName);
    }
    final docsDir = await getApplicationDocumentsDirectory();
    final exportDir = Directory(p.join(docsDir.path, 'esportazioni_db'));
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final destPath = p.join(exportDir.path, 'oneapp_scadenze_$stamp.db');
    return src.copy(destPath);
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
        final folderPath = p.dirname(exportedFile.path);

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
                    child: Icon(Icons.email_outlined, color: Color(0xFF1565C0)),
                  ),
                  title: const Text('Invia tramite Email (con allegato)'),
                  subtitle: const Text('Apre il client email e apre la cartella del file da allegare'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _avviaInvioEmailConFile(context, exportedFile);
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFE8F5E9),
                    child: Icon(Icons.chat_outlined, color: Color(0xFF2E7D32)),
                  ),
                  title: const Text('Invia su WhatsApp (allega file)'),
                  subtitle: const Text('Apre WhatsApp e seleziona il file database da allegare'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _avviaInvioWhatsAppConFile(context, exportedFile);
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF5F5F5),
                    child: Icon(Icons.folder_open, color: Colors.black87),
                  ),
                  title: const Text('Apri cartella file esportato'),
                  subtitle: Text(folderPath, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _apriCartellaFile(context, exportedFile);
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

  Future<void> _apriCartellaFile(BuildContext context, File file) async {
    try {
      if (Platform.isWindows) {
        await Process.run('explorer.exe', ['/select,', file.path]);
      } else if (Platform.isMacOS) {
        await Process.run('open', ['-R', file.path]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [p.dirname(file.path)]);
      } else {
        final uri = Uri.directory(p.dirname(file.path));
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Percorso file: ${file.path} ($e)')),
      );
    }
  }

  Future<void> _avviaInvioEmailConFile(BuildContext context, File file) async {
    await Clipboard.setData(ClipboardData(text: file.path));
    await _apriCartellaFile(context, file);

    final subject = Uri.encodeComponent('Backup Database OneApp (${p.basename(file.path)})');
    final body = Uri.encodeComponent(
      'In allegato il file di backup del database OneApp:\n'
      'Nome file: ${p.basename(file.path)}\n'
      'Percorso locale: ${file.path}',
    );
    final mailtoUri = Uri.parse('mailto:?subject=$subject&body=$body');

    bool openedMail = false;
    try {
      openedMail = await launchUrl(mailtoUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      openedMail = false;
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Text(
          openedMail
              ? 'Email aperta e cartella del file mostrata: allega "${p.basename(file.path)}".'
              : 'Cartella aperta e percorso copiato: allega manualmente "${p.basename(file.path)}" nella tua email.',
        ),
      ),
    );
  }

  Future<void> _avviaInvioWhatsAppConFile(BuildContext context, File file) async {
    await Clipboard.setData(ClipboardData(text: file.path));
    await _apriCartellaFile(context, file);

    final text = Uri.encodeComponent(
      'Backup Database OneApp: ${p.basename(file.path)} (percorso: ${file.path})',
    );
    final waUri = Uri.parse('https://wa.me/?text=$text');

    bool openedWa = false;
    try {
      openedWa = await launchUrl(waUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      openedWa = false;
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Text(
          openedWa
              ? 'WhatsApp aperto e file evidenziato nella cartella: seleziona "${p.basename(file.path)}" come allegato.'
              : 'File evidenziato nella cartella e percorso copiato: allega "${p.basename(file.path)}" su WhatsApp.',
        ),
      ),
    );
  }
}
