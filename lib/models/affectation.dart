/// Affectation d'un conducteur à un véhicule (table `affectations`).
/// Table ajoutée au schéma proposé pour conserver l'historique.
class Affectation {
  const Affectation({
    this.id,
    required this.vehiculeId,
    required this.conducteurId,
    required this.dateDebut,
    this.dateFin,
  });

  final int? id;
  final int vehiculeId;
  final int conducteurId;
  final DateTime dateDebut;
  final DateTime? dateFin;

  bool get estActive => dateFin == null;

  Affectation copyWith({
    int? id,
    int? vehiculeId,
    int? conducteurId,
    DateTime? dateDebut,
    DateTime? dateFin,
    bool effacerDateFin = false,
  }) {
    return Affectation(
      id: id ?? this.id,
      vehiculeId: vehiculeId ?? this.vehiculeId,
      conducteurId: conducteurId ?? this.conducteurId,
      dateDebut: dateDebut ?? this.dateDebut,
      dateFin: effacerDateFin ? null : (dateFin ?? this.dateFin),
    );
  }

  Map<String, Object?> toSqliteMap() {
    return {
      if (id != null) 'id': id,
      'vehicule_id': vehiculeId,
      'conducteur_id': conducteurId,
      'date_debut': dateDebut.toIso8601String(),
      'date_fin': dateFin?.toIso8601String(),
    };
  }

  factory Affectation.fromSqliteMap(Map<String, Object?> map) {
    return Affectation(
      id: map['id'] as int?,
      vehiculeId: (map['vehicule_id'] as int?) ?? 0,
      conducteurId: (map['conducteur_id'] as int?) ?? 0,
      dateDebut:
          DateTime.tryParse((map['date_debut'] ?? '') as String) ??
              DateTime.now(),
      dateFin: map['date_fin'] == null
          ? null
          : DateTime.tryParse(map['date_fin'] as String),
    );
  }

  Map<String, Object?> toFirestoreMap() {
    return {
      'vehicule_id': vehiculeId,
      'conducteur_id': conducteurId,
      'date_debut': dateDebut.toIso8601String(),
      'date_fin': dateFin?.toIso8601String(),
    };
  }

  factory Affectation.fromFirestoreMap(int id, Map<String, dynamic> map) {
    return Affectation(
      id: id,
      vehiculeId: (map['vehicule_id'] as num? ?? 0).toInt(),
      conducteurId: (map['conducteur_id'] as num? ?? 0).toInt(),
      dateDebut:
          DateTime.tryParse((map['date_debut'] ?? '') as String) ??
              DateTime.now(),
      dateFin: map['date_fin'] == null
          ? null
          : DateTime.tryParse(map['date_fin'] as String),
    );
  }
}
