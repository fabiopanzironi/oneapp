import 'dart:convert';

class FedeltaCard {
  final int? id;
  final String nome;
  final String codice;
  final String? _previewPath;
  final List<String> filePaths;
  final int sortOrder;

  const FedeltaCard({
    this.id,
    required this.nome,
    required this.codice,
    String? imagePath,
    this.filePaths = const [],
    this.sortOrder = 0,
  }) : _previewPath = imagePath;

  /// Documents use nome for the description and codice for the notes.
  bool matchesDocumentQuery(String query) {
    final text = query.trim().toLowerCase();
    return text.isEmpty ||
        nome.toLowerCase().contains(text) ||
        codice.toLowerCase().contains(text);
  }

  /// Old single-image records are interpreted as one attachment.
  List<String> get attachments {
    final files = <String>{for (final file in filePaths) if (file.trim().isNotEmpty) file};
    if (_previewPath != null && _previewPath.trim().isNotEmpty) files.add(_previewPath);
    return List.unmodifiable(files);
  }

  /// Legacy imagePath is also the cover shown in the list.
  String? get imagePath {
    final files = attachments;
    if (files.isEmpty) return null;
    return files.contains(_previewPath) ? _previewPath : files.first;
  }

  FedeltaCard copyWith({
    int? id,
    String? nome,
    String? codice,
    String? imagePath,
    bool clearImage = false,
    List<String>? filePaths,
    int? sortOrder,
  }) {
    final files = filePaths ?? attachments;
    final preview = clearImage ? null : (imagePath ?? this.imagePath);
    return FedeltaCard(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      codice: codice ?? this.codice,
      imagePath: preview != null && files.contains(preview) ? preview :
          (files.isNotEmpty ? files.first : null),
      filePaths: files,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  FedeltaCard replaceAttachment(String? oldPath, String replacement) {
    final files = attachments.toList();
    final index = files.indexOf(oldPath ?? '');
    if (index >= 0) {
      files[index] = replacement;
    } else {
      files.add(replacement);
    }
    return copyWith(filePaths: files,
      imagePath: imagePath == oldPath || imagePath == null ? replacement : imagePath);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nome': nome,
      'codice': codice,
      'imagePath': imagePath,
      'attachmentPaths': jsonEncode(attachments),
      'sortOrder': sortOrder,
    };
  }

  factory FedeltaCard.fromMap(Map<String, dynamic> map) {
    List<String> files = [];
    try {
      final raw = map['attachmentPaths'];
      if (raw is String) {
        final decoded = jsonDecode(raw);
        if (decoded is List) files = decoded.whereType<String>().toList();
      }
    } catch (_) {
      // A damaged/legacy attachment list must not hide the original image.
    }
    return FedeltaCard(
      id: map['id'] as int?,
      nome: (map['nome'] as String?) ?? '',
      codice: (map['codice'] as String?) ?? '',
      imagePath: map['imagePath'] as String?,
      filePaths: files,
      sortOrder: (map['sortOrder'] as int?) ?? 0,
    );
  }
}
