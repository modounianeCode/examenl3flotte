/// Station-service (table `stations`).
class Station {
  const Station({
    this.id,
    required this.nom,
    required this.ville,
    required this.adresse,
    this.contact = '',
    this.actif = true,
  });

  final int? id;
  final String nom;
  final String ville;
  final String adresse;
  final String contact;
  final bool actif;

  Station copyWith({
    int? id,
    String? nom,
    String? ville,
    String? adresse,
    String? contact,
    bool? actif,
  }) {
    return Station(
      id: id ?? this.id,
      nom: nom ?? this.nom,
      ville: ville ?? this.ville,
      adresse: adresse ?? this.adresse,
      contact: contact ?? this.contact,
      actif: actif ?? this.actif,
    );
  }

  Map<String, Object?> toSqliteMap() {
    return {
      if (id != null) 'id': id,
      'nom': nom,
      'ville': ville,
      'adresse': adresse,
      'contact': contact,
      'actif': actif ? 1 : 0,
    };
  }

  factory Station.fromSqliteMap(Map<String, Object?> map) {
    return Station(
      id: map['id'] as int?,
      nom: (map['nom'] ?? '') as String,
      ville: (map['ville'] ?? '') as String,
      adresse: (map['adresse'] ?? '') as String,
      contact: (map['contact'] ?? '') as String,
      actif: (map['actif'] as int? ?? 1) == 1,
    );
  }

  Map<String, Object?> toFirestoreMap() {
    return {
      'nom': nom,
      'ville': ville,
      'adresse': adresse,
      'contact': contact,
      'actif': actif,
    };
  }

  factory Station.fromFirestoreMap(int id, Map<String, dynamic> map) {
    return Station(
      id: id,
      nom: (map['nom'] ?? '') as String,
      ville: (map['ville'] ?? '') as String,
      adresse: (map['adresse'] ?? '') as String,
      contact: (map['contact'] ?? '') as String,
      actif: (map['actif'] ?? true) as bool,
    );
  }
}
