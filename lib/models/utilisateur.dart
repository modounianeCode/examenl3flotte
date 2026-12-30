/// Profil utilisateur stocké en SQLite et dans Firestore (`users/{uid}`).
/// Aucun mot de passe n'est conservé : Firebase Auth s'en charge.
class Utilisateur {
  const Utilisateur({
    this.id,
    required this.uidDistant,
    required this.nom,
    required this.prenom,
    required this.adresse,
    required this.telephone,
    required this.email,
    required this.role,
  });

  final int? id;
  final String uidDistant;
  final String nom;
  final String prenom;
  final String adresse;
  final String telephone;
  final String email;
  final String role;

  String get nomComplet => '$prenom $nom'.trim();

  Utilisateur copyWith({
    int? id,
    String? uidDistant,
    String? nom,
    String? prenom,
    String? adresse,
    String? telephone,
    String? email,
    String? role,
  }) {
    return Utilisateur(
      id: id ?? this.id,
      uidDistant: uidDistant ?? this.uidDistant,
      nom: nom ?? this.nom,
      prenom: prenom ?? this.prenom,
      adresse: adresse ?? this.adresse,
      telephone: telephone ?? this.telephone,
      email: email ?? this.email,
      role: role ?? this.role,
    );
  }

  Map<String, Object?> toSqliteMap() {
    return {
      if (id != null) 'id': id,
      'uid_distant': uidDistant,
      'nom': nom,
      'prenom': prenom,
      'adresse': adresse,
      'telephone': telephone,
      'email': email,
      'role': role,
    };
  }

  factory Utilisateur.fromSqliteMap(Map<String, Object?> map) {
    return Utilisateur(
      id: map['id'] as int?,
      uidDistant: (map['uid_distant'] ?? '') as String,
      nom: (map['nom'] ?? '') as String,
      prenom: (map['prenom'] ?? '') as String,
      adresse: (map['adresse'] ?? '') as String,
      telephone: (map['telephone'] ?? '') as String,
      email: (map['email'] ?? '') as String,
      role: (map['role'] ?? '') as String,
    );
  }

  Map<String, Object?> toFirestoreMap() {
    return {
      'nom': nom,
      'prenom': prenom,
      'adresse': adresse,
      'telephone': telephone,
      'email': email,
      'role': role,
    };
  }

  factory Utilisateur.fromFirestoreMap(String uid, Map<String, dynamic> map) {
    return Utilisateur(
      uidDistant: uid,
      nom: (map['nom'] ?? '') as String,
      prenom: (map['prenom'] ?? '') as String,
      adresse: (map['adresse'] ?? '') as String,
      telephone: (map['telephone'] ?? '') as String,
      email: (map['email'] ?? '') as String,
      role: (map['role'] ?? '') as String,
    );
  }
}
