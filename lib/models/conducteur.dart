/// Conducteur (table `conducteurs`).
class Conducteur {
  const Conducteur({
    this.id,
    required this.nom,
    required this.prenom,
    this.telephone = '',
    this.email = '',
    this.numeroPermis,
  });

  final int? id;
  final String nom;
  final String prenom;
  final String telephone;
  final String email;
  final String? numeroPermis;

  String get nomComplet => '$prenom $nom'.trim();

  Conducteur copyWith({
    int? id,
    String? nom,
    String? prenom,
    String? telephone,
    String? email,
    String? numeroPermis,
  }) {
    return Conducteur(
      id: id ?? this.id,
      nom: nom ?? this.nom,
      prenom: prenom ?? this.prenom,
      telephone: telephone ?? this.telephone,
      email: email ?? this.email,
      numeroPermis: numeroPermis ?? this.numeroPermis,
    );
  }

  Map<String, Object?> toSqliteMap() {
    return {
      if (id != null) 'id': id,
      'nom': nom,
      'prenom': prenom,
      'telephone': telephone,
      'email': email,
      'numero_permis': numeroPermis,
    };
  }

  factory Conducteur.fromSqliteMap(Map<String, Object?> map) {
    return Conducteur(
      id: map['id'] as int?,
      nom: (map['nom'] ?? '') as String,
      prenom: (map['prenom'] ?? '') as String,
      telephone: (map['telephone'] ?? '') as String,
      email: (map['email'] ?? '') as String,
      numeroPermis: map['numero_permis'] as String?,
    );
  }

  Map<String, Object?> toFirestoreMap() {
    return {
      'nom': nom,
      'prenom': prenom,
      'telephone': telephone,
      'email': email,
      'numero_permis': numeroPermis,
    };
  }

  factory Conducteur.fromFirestoreMap(int id, Map<String, dynamic> map) {
    return Conducteur(
      id: id,
      nom: (map['nom'] ?? '') as String,
      prenom: (map['prenom'] ?? '') as String,
      telephone: (map['telephone'] ?? '') as String,
      email: (map['email'] ?? '') as String,
      numeroPermis: map['numero_permis'] as String?,
    );
  }
}
