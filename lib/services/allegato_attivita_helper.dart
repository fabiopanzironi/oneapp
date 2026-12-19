import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AllegatoAttivitaHelper {
  AllegatoAttivitaHelper._();

  static const MethodChannel _openFileChannel = MethodChannel('ainapp/open_file');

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

  static const int maxAllegati = 3;
  static const String _multiSeparator = '|||';

  static List<String> decodeAllegati(String? rawPath) {
    if (rawPath == null || rawPath.trim().isEmpty) return const [];
    final parts = rawPath.split(_multiSeparator);
    final result = <String>[];
    for (final part in parts) {
      final clean = part.trim();
      if (clean.isNotEmpty && !result.contains(clean)) {
        result.add(clean);
        if (result.length >= maxAllegati) break;
      }
    }
    return result;
  }

  static String? encodeAllegati(List<String> paths) {
    final cleanList = <String>[];
    for (final item in paths) {
      final clean = item.trim();
      if (clean.isNotEmpty && !cleanList.contains(clean)) {
        cleanList.add(clean);
        if (cleanList.length >= maxAllegati) break;
      }
    }
    if (cleanList.isEmpty) return null;
    return cleanList.join(_multiSeparator);
  }

  static String mimeTypeForExtension(String ext) {
    switch (ext.toLowerCase()) {
      case 'pdf':
        return 'application/pdf';
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'txt':
        return 'text/plain';
      case 'html':
      case 'htm':
        return 'text/html';
      default:
        return '*/*';
    }
  }

  /// Apre il file allegato tramite canale nativo se disponibile, oppure usa un visualizzatore interno
  /// senza mostrare messaggi che richiedono modifiche XML.
  static Future<void> apriAllegatoConProgramma(
    BuildContext context,
    String? rawPath,
  ) async {
    if (kIsWeb) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Apertura allegati locali non supportata su Web.')),
      );
      return;
    }

    final resolvedPath = await risolviPercorsoAllegato(rawPath);
    if (resolvedPath == null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File allegato non trovato sul dispositivo.')),
      );
      return;
    }

    final ext = p.extension(resolvedPath).replaceAll('.', '').toLowerCase();
    final mime = mimeTypeForExtension(ext);

    try {
      final result = await OpenFilex.open(
        resolvedPath,
        type: mime == '*/*' ? null : mime,
      );
      if (result.type == ResultType.done) return;
    } catch (_) {}

    try {
      final opened = await _openFileChannel.invokeMethod<bool>(
        'openFile',
        {
          'path': resolvedPath,
          'mimeType': mime,
        },
      );
      if (opened == true) return;
    } on MissingPluginException {
      // Fallback interno senza mostrare messaggi sull'XML
    } catch (_) {
      // Fallback interno se il canale nativo non è ancora attivo
    }

    if (!context.mounted) return;
    await _mostraAnteprimaInterna(context, resolvedPath, ext);
  }

  static Future<void> _mostraAnteprimaInterna(
    BuildContext context,
    String filePath,
    String ext,
  ) async {
    final fileName = p.basename(filePath);
    final isImage = ['png', 'jpg', 'jpeg', 'webp', 'gif'].contains(ext);
    final isText = ['txt', 'html', 'htm', 'csv', 'json', 'md', 'log', 'xml'].contains(ext);

    String? textContent;
    if (isText) {
      try {
        final raw = await File(filePath).readAsString();
        textContent = raw.length > 15000 ? '${raw.substring(0, 15000)}\n... [contenuto troncato]' : raw;
      } catch (_) {
        textContent = null;
      }
    }

    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          fileName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isImage)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(filePath),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Text("Impossibile caricare l'anteprima immagine."),
                    ),
                  )
                else if (textContent != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: SelectableText(
                      textContent,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    ),
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Formato: .${ext.isEmpty ? 'file' : ext}'),
                      const SizedBox(height: 6),
                      const Text(
                        'Percorso salvato sul dispositivo:',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        filePath,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: filePath));
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Percorso copiato negli appunti')),
                );
              }
            },
            child: const Text('Copia percorso'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Chiudi'),
          ),
        ],
      ),
    );
  }

  static Future<String?> scegliESalvaAllegato({BuildContext? context}) async {
    if (kIsWeb) {
      throw UnsupportedError(
        'La selezione file locali su Web non è supportata.',
      );
    }

    String scelta = 'file';
    if (context != null && context.mounted) {
      final res = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: Colors.white,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.attach_file, color: Color(0xFF1565C0)),
                title: const Text('Scegli documento o file (PDF, Word, Excel, TXT, HTML, Immagini)'),
                subtitle: const Text('Apre il selettore file del dispositivo'),
                onTap: () => Navigator.pop(ctx, 'file'),
              ),
              ListTile(
                leading: const Icon(Icons.image_outlined, color: Color(0xFF1565C0)),
                title: const Text('Scegli immagine da Galleria (PNG / JPG)'),
                onTap: () => Navigator.pop(ctx, 'image'),
              ),
            ],
          ),
        ),
      );
      if (res == null) return null;
      scelta = res;
    }

    if (scelta == 'image') {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 100);
      if (picked == null) return null;
      return _copiaInCartellaAllegati(File(picked.path), p.basename(picked.path));
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: estensioniConsentite,
      allowMultiple: false,
      withData: true,
    );

    if (result == null || result.files.isEmpty) return null;
    final pickedFile = result.files.single;
    final originalName = pickedFile.name;

    if (pickedFile.path != null && pickedFile.path!.isNotEmpty) {
      final src = File(pickedFile.path!);
      if (await src.exists()) {
        return _copiaInCartellaAllegati(src, originalName);
      }
    }

    if (pickedFile.bytes != null && pickedFile.bytes!.isNotEmpty) {
      return _salvaBytesInCartellaAllegati(pickedFile.bytes!, originalName);
    }

    throw FileSystemException('Impossibile leggere il file selezionato', originalName);
  }

  static Future<String> _salvaBytesInCartellaAllegati(
    Uint8List bytes,
    String originalName,
  ) async {
    final ext = p.extension(originalName).replaceAll('.', '').toLowerCase();
    if (!estensioniConsentite.contains(ext)) {
      throw FormatException(
        'Formato non supportato (.$ext). Ammessi: PDF, PNG, JPG, Word, Excel, TXT, HTML.',
      );
    }
    final destPath = await _buildDestPath(originalName, ext);
    final destFile = File(destPath);
    await destFile.writeAsBytes(bytes, flush: true);
    if (!await destFile.exists()) {
      throw FileSystemException('Salvataggio allegato non riuscito', destPath);
    }
    return destPath;
  }

  static Future<String> _copiaInCartellaAllegati(File srcFile, String originalName) async {
    final ext = p.extension(originalName).replaceAll('.', '').toLowerCase();
    if (!estensioniConsentite.contains(ext)) {
      throw FormatException(
        'Formato non supportato (.$ext). Ammessi: PDF, PNG, JPG, Word, Excel, TXT, HTML.',
      );
    }
    final destPath = await _buildDestPath(originalName, ext);
    final copied = await srcFile.copy(destPath);
    if (!await copied.exists()) {
      throw FileSystemException('Copia allegato non riuscita', destPath);
    }
    return copied.path;
  }

  static Future<String> _buildDestPath(String originalName, String ext) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docsDir.path, 'allegati_attivita'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final safeBase = p
        .basenameWithoutExtension(originalName)
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return p.join(
      dir.path,
      '${DateTime.now().millisecondsSinceEpoch}_$safeBase.$ext',
    );
  }

  static Future<String?> risolviPercorsoAllegato(String? rawPath) async {
    if (kIsWeb || rawPath == null || rawPath.trim().isEmpty) return null;
    final direct = File(rawPath.trim());
    if (await direct.exists()) return direct.path;

    final fileName = p.basename(rawPath.trim());
    if (fileName.isEmpty) return null;
    final docsDir = await getApplicationDocumentsDirectory();
    final candidate = File(p.join(docsDir.path, 'allegati_attivita', fileName));
    if (await candidate.exists()) return candidate.path;
    return null;
  }
}
