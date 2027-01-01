import '../utils/constantes.dart';

/// Bon de carburant (table `bons_carburant`).
class BonCarburant {
  const BonCarburant({
    this.id,
    required this.numeroBon,
    required this.dateHeure,
    required this.vehiculeId,
    required this.conducteurId,
    required this.stationId,
    required this.typeCarburant,
    required this.litres,
    required this.prixUnitaire,
    required this.montant,
    required this.kilometrage,
    this.statut = Constantes.statutCree,
    this.cheminImage,
    this.statutSync = Constantes.syncEnAttente,
  });

  final int? id;
  final String numeroBon;
  final DateTime dateHeure;
  final int vehiculeId;
  final int conducteurId;
  final int stationId;
  final String typeCarburant;
  final double litres;
  final double prixUnitaire;
  final double montant;
  final double kilometrage;
  final String statut;
  final String? cheminImage;
  final String statutSync;

  BonCarburant copyWith({
    int? id,
    String? numeroBon,
    DateTime? dateHeure,
    int? vehiculeId,
    int? conducteurId,
    int? stationId,
    String? typeCarburant,
    double? litres,
    double? prixUnitaire,
    double? montant,
    double? kilometrage,
    String? statut,
    String? cheminImage,
    bool effacerCheminImage = false,
    String? statutSync,
  }) {
    return BonCarburant(
      id: id ?? this.id,
      numeroBon: numeroBon ?? this.numeroBon,
      dateHeure: dateHeure ?? this.dateHeure,
      vehiculeId: vehiculeId ?? this.vehiculeId,
      conducteurId: conducteurId ?? this.conducteurId,
      stationId: stationId ?? this.stationId,
      typeCarburant: typeCarburant ?? this.typeCarburant,
      litres: litres ?? this.litres,
      prixUnitaire: prixUnitaire ?? this.prixUnitaire,
      montant: montant ?? this.montant,
      kilometrage: kilometrage ?? this.kilometrage,
      statut: statut ?? this.statut,
      cheminImage:
          effacerCheminImage ? null : (cheminImage ?? this.cheminImage),
      statutSync: statutSync ?? this.statutSync,
    );
  }

  Map<String, Object?> toSqliteMap() {
    return {
      if (id != null) 'id': id,
      'numero_bon': numeroBon,
      'date_heure': dateHeure.toIso8601String(),
      'vehicule_id': vehiculeId,
      'conducteur_id': conducteurId,
      'station_id': stationId,
      'type_carburant': typeCarburant,
      'litres': litres,
      'prix_unitaire': prixUnitaire,
      'montant': montant,
      'kilometrage': kilometrage,
      'statut': statut,
      'chemin_image': cheminImage,
      'statut_sync': statutSync,
    };
  }

  factory BonCarburant.fromSqliteMap(Map<String, Object?> map) {
    return BonCarburant(
      id: map['id'] as int?,
      numeroBon: (map['numero_bon'] ?? '') as String,
      dateHeure:
          DateTime.tryParse((map['date_heure'] ?? '') as String) ??
              DateTime.now(),
      vehiculeId: (map['vehicule_id'] as int?) ?? 0,
      conducteurId: (map['conducteur_id'] as int?) ?? 0,
      stationId: (map['station_id'] as int?) ?? 0,
      typeCarburant: (map['type_carburant'] ?? '') as String,
      litres: (map['litres'] as num? ?? 0).toDouble(),
      prixUnitaire: (map['prix_unitaire'] as num? ?? 0).toDouble(),
      montant: (map['montant'] as num? ?? 0).toDouble(),
      kilometrage: (map['kilometrage'] as num? ?? 0).toDouble(),
      statut: (map['statut'] ?? Constantes.statutCree) as String,
      cheminImage: map['chemin_image'] as String?,
      statutSync:
          (map['statut_sync'] ?? Constantes.syncEnAttente) as String,
    );
  }

  Map<String, Object?> toFirestoreMap() {
    return {
      'numero_bon': numeroBon,
      'date_heure': dateHeure.toIso8601String(),
      'vehicule_id': vehiculeId,
      'conducteur_id': conducteurId,
      'station_id': stationId,
      'type_carburant': typeCarburant,
      'litres': litres,
      'prix_unitaire': prixUnitaire,
      'montant': montant,
      'kilometrage': kilometrage,
      'statut': statut,
      'chemin_image': cheminImage,
      'statut_sync': statutSync,
    };
  }

  factory BonCarburant.fromFirestoreMap(int id, Map<String, dynamic> map) {
    return BonCarburant(
      id: id,
      numeroBon: (map['numero_bon'] ?? '') as String,
      dateHeure:
          DateTime.tryParse((map['date_heure'] ?? '') as String) ??
              DateTime.now(),
      vehiculeId: (map['vehicule_id'] as num? ?? 0).toInt(),
      conducteurId: (map['conducteur_id'] as num? ?? 0).toInt(),
      stationId: (map['station_id'] as num? ?? 0).toInt(),
      typeCarburant: (map['type_carburant'] ?? '') as String,
      litres: (map['litres'] as num? ?? 0).toDouble(),
      prixUnitaire: (map['prix_unitaire'] as num? ?? 0).toDouble(),
      montant: (map['montant'] as num? ?? 0).toDouble(),
      kilometrage: (map['kilometrage'] as num? ?? 0).toDouble(),
      statut: (map['statut'] ?? Constantes.statutCree) as String,
      cheminImage: map['chemin_image'] as String?,
      statutSync:
          (map['statut_sync'] ?? Constantes.syncEnAttente) as String,
    );
  }
}
