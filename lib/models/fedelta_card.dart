class FedeltaCard {
  final int? id;
  final String nome;
  final String codice;
  final String? imagePath;
  final int sortOrder;

  const FedeltaCard({
    this.id,
    required this.nome,
    required this.codice,
    this.imagePath,
    this.sortOrder = 0,
  });

  FedeltaCard copyWith({
    int? id,
    String? nome,
    String? codice,
    String? imagePath,
    bool clearImage = false,
    int? sortOrder,
  }) {
    return FedeltaCard(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      codice: codice ?? this.codice,
      imagePath: clearImage ? null : (imagePath ?? this.imagePath),
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nome': nome,
      'codice': codice,
      'imagePath': imagePath,
      'sortOrder': sortOrder,
    };
  }

  factory FedeltaCard.fromMap(Map<String, dynamic> map) {
    return FedeltaCard(
      id: map['id'] as int?,
      nome: (map['nome'] as String?) ?? '',
      codice: (map['codice'] as String?) ?? '',
      imagePath: map['imagePath'] as String?,
      sortOrder: (map['sortOrder'] as int?) ?? 0,
    );
  }
}
