class CategoriaModel {
  final int? id;
  final String nome;
  final String? iconaPath;

  const CategoriaModel({
    this.id,
    required this.nome,
    this.iconaPath,
  });

  CategoriaModel copyWith({
    int? id,
    String? nome,
    String? iconaPath,
    bool clearIcona = false,
  }) {
    return CategoriaModel(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      iconaPath: clearIcona ? null : (iconaPath ?? this.iconaPath),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nome': nome,
      'icona_path': iconaPath,
    };
  }

  factory CategoriaModel.fromMap(Map<String, dynamic> map) {
    final rawIcon = map['icona_path'] ?? map['iconaPath'];
    return CategoriaModel(
      id: map['id'] as int?,
      nome: ((map['nome'] ?? '') as String).trim(),
      iconaPath: (rawIcon is String && rawIcon.trim().isNotEmpty)
          ? rawIcon.trim()
          : null,
    );
  }
}
