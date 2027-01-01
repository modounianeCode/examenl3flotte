/// Véhicule de la flotte (table `vehicules`).
class Vehicule {
  const Vehicule({
    this.id,
    required this.immatriculation,
    required this.marqueModele,
    required this.type,
    required this.carburant,
    required this.capaciteReservoir,
    required this.kilometrage,
    required this.etat,
    this.conducteurId,
  });

  final int? id;
  final String immatriculation;
  final String marqueModele;
  final String type;
  final String carburant;
  final double capaciteReservoir;
  final double kilometrage;
  final String etat;
  final int? conducteurId;

  Vehicule copyWith({
    int? id,
    String? immatriculation,
    String? marqueModele,
    String? type,
    String? carburant,
    double? capaciteReservoir,
    double? kilometrage,
    String? etat,
    int? conducteurId,
    bool effacerConducteur = false,
  }) {
    return Vehicule(
      id: id ?? this.id,
      immatriculation: immatriculation ?? this.immatriculation,
      marqueModele: marqueModele ?? this.marqueModele,
      type: type ?? this.type,
      carburant: carburant ?? this.carburant,
      capaciteReservoir: capaciteReservoir ?? this.capaciteReservoir,
      kilometrage: kilometrage ?? this.kilometrage,
      etat: etat ?? this.etat,
      conducteurId:
          effacerConducteur ? null : (conducteurId ?? this.conducteurId),
    );
  }

  Map<String, Object?> toSqliteMap() {
    return {
      if (id != null) 'id': id,
      'immatriculation': immatriculation,
      'marque_modele': marqueModele,
      'type': type,
      'carburant': carburant,
      'capacite_reservoir': capaciteReservoir,
      'kilometrage': kilometrage,
      'etat': etat,
      'conducteur_id': conducteurId,
    };
  }

  factory Vehicule.fromSqliteMap(Map<String, Object?> map) {
    return Vehicule(
      id: map['id'] as int?,
      immatriculation: (map['immatriculation'] ?? '') as String,
      marqueModele: (map['marque_modele'] ?? '') as String,
      type: (map['type'] ?? '') as String,
      carburant: (map['carburant'] ?? '') as String,
      capaciteReservoir: (map['capacite_reservoir'] as num? ?? 0).toDouble(),
      kilometrage: (map['kilometrage'] as num? ?? 0).toDouble(),
      etat: (map['etat'] ?? '') as String,
      conducteurId: map['conducteur_id'] as int?,
    );
  }

  Map<String, Object?> toFirestoreMap() {
    return {
      'immatriculation': immatriculation,
      'marque_modele': marqueModele,
      'type': type,
      'carburant': carburant,
      'capacite_reservoir': capaciteReservoir,
      'kilometrage': kilometrage,
      'etat': etat,
      'conducteur_id': conducteurId,
    };
  }

  factory Vehicule.fromFirestoreMap(int id, Map<String, dynamic> map) {
    return Vehicule(
      id: id,
      immatriculation: (map['immatriculation'] ?? '') as String,
      marqueModele: (map['marque_modele'] ?? '') as String,
      type: (map['type'] ?? '') as String,
      carburant: (map['carburant'] ?? '') as String,
      capaciteReservoir:
          (map['capacite_reservoir'] as num? ?? 0).toDouble(),
      kilometrage: (map['kilometrage'] as num? ?? 0).toDouble(),
      etat: (map['etat'] ?? '') as String,
      conducteurId: map['conducteur_id'] as int?,
    );
  }
}
