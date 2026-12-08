class FedeltaCard {
  final int? id;
  final String nome;
  final String codice;
  final String? imagePath;

  FedeltaCard({
    this.id,
    required this.nome,
    required this.codice,
    this.imagePath,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nome': nome,
      'codice': codice,
      'image_path': imagePath,
    };
  }

  factory FedeltaCard.fromMap(Map<String, dynamic> map) {
    return FedeltaCard(
      id: map['id'] as int?,
      nome: (map['nome'] ?? '') as String,
      codice: (map['codice'] ?? '') as String,
      imagePath: map['image_path'] as String?,
    );
  }
}
