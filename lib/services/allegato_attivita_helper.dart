import 'dart:io';
import 'package:file_picker/file_picker.dart';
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

    // Usa il selettore file nativo per PDF, DOC, DOCX, XLS, XLSX, TXT, HTML, PNG, JPG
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

    // Fallback nel caso Android/cloud provider restituisca i byte in memoria senza path diretto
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
