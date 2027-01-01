import 'dart:math' as math;

import '../database/bon_dao.dart';
import '../models/vehicule.dart';
import '../utils/constantes.dart';

/// Résultat d'un contrôle métier sur un bon de carburant.
class ResultatControle {
  const ResultatControle({required this.erreurs});

  final List<String> erreurs;

  bool get estValide => erreurs.isEmpty;
}

/// Contrôles avant enregistrement d'un bon :
/// - montant ≈ litres × prix unitaire ;
/// - litres ≤ capacité du réservoir ;
/// - kilométrage strictement supérieur au précédent ;
/// - pas de doublon (numéro de bon ou mêmes données).
class ControleService {
  ControleService({BonDao? bonDao}) : _bonDao = bonDao ?? BonDao();

  final BonDao _bonDao;

  static const double toleranceMontant = 5.0;

  bool montantCoherent({
    required double litres,
    required double prixUnitaire,
    required double montant,
  }) {
    if (litres <= 0 || prixUnitaire <= 0 || montant <= 0) return false;
    final attendu = litres * prixUnitaire;
    final tolerance = math.max(toleranceMontant, attendu * 0.01);
    return (montant - attendu).abs() <= tolerance;
  }

  bool capaciteRespectee({
    required double litres,
    required double capaciteReservoir,
  }) {
    if (litres <= 0) return false;
    if (capaciteReservoir <= 0) return true;
    return litres <= capaciteReservoir;
  }

  bool kilometrageCroissant({
    required double kilometrage,
    required double kilometragePrecedent,
  }) {
    return kilometrage > kilometragePrecedent;
  }

  Future<bool> estDoublon({
    required String numeroBon,
    required int vehiculeId,
    required DateTime dateHeure,
    required double litres,
    required double montant,
    int? saufId,
  }) {
    return _bonDao.existeDoublon(
      numeroBon: numeroBon,
      vehiculeId: vehiculeId,
      dateHeure: dateHeure,
      litres: litres,
      montant: montant,
      saufId: saufId,
    );
  }

  /// Vérifie toutes les règles et retourne la liste des anomalies.
  Future<ResultatControle> verifierBon({
    required String numeroBon,
    required DateTime dateHeure,
    required Vehicule? vehicule,
    required int? conducteurId,
    required int? stationId,
    required String typeCarburant,
    required double litres,
    required double prixUnitaire,
    required double montant,
    required double kilometrage,
    int? saufId,
    double? kilometragePrecedent,
  }) async {
    final erreurs = <String>[];

    if (numeroBon.trim().isEmpty) {
      erreurs.add('Le numéro du bon est obligatoire.');
    }
    if (vehicule == null || vehicule.id == null) {
      erreurs.add('Sélectionnez le véhicule concerné.');
    }
    if (conducteurId == null) {
      erreurs.add('Sélectionnez le conducteur.');
    }
    if (stationId == null) {
      erreurs.add('Sélectionnez la station-service.');
    }
    if (typeCarburant.trim().isEmpty) {
      erreurs.add('Sélectionnez le type de carburant.');
    }
    if (litres <= 0) {
      erreurs.add('La quantité de litres doit être supérieure à 0.');
    }
    if (prixUnitaire <= 0) {
      erreurs.add('Le prix unitaire doit être supérieur à 0.');
    }
    if (montant <= 0) {
      erreurs.add('Le montant doit être supérieur à 0.');
    }
    if (kilometrage <= 0) {
      erreurs.add('Le kilométrage doit être supérieur à 0.');
    }

    if (erreurs.isNotEmpty) {
      return ResultatControle(erreurs: erreurs);
    }

    if (!montantCoherent(
      litres: litres,
      prixUnitaire: prixUnitaire,
      montant: montant,
    )) {
      final attendu = litres * prixUnitaire;
      erreurs.add(
        'Montant incohérent : ${litres.toStringAsFixed(2)} L × '
        '${prixUnitaire.toStringAsFixed(0)} FCFA ≈ '
        '${attendu.toStringAsFixed(0)} FCFA (saisi : ${montant.toStringAsFixed(0)} FCFA).',
      );
    }

    if (!capaciteRespectee(
      litres: litres,
      capaciteReservoir: vehicule!.capaciteReservoir,
    )) {
      erreurs.add(
        'Litres supérieurs à la capacité du réservoir '
        '(${vehicule.capaciteReservoir.toStringAsFixed(0)} L).',
      );
    }

    final kilometrageReference = kilometragePrecedent ?? vehicule.kilometrage;
    if (!kilometrageCroissant(
      kilometrage: kilometrage,
      kilometragePrecedent: kilometrageReference,
    )) {
      erreurs.add(
        'Le kilométrage doit être supérieur au kilométrage précédent '
        '(${kilometrageReference.toStringAsFixed(0)} km).',
      );
    }

    if (typeCarburant.trim().isNotEmpty &&
        vehicule.carburant.trim().isNotEmpty &&
        typeCarburant != vehicule.carburant) {
      // Avertissement bloquant uniquement si le carburant ne correspond pas.
      erreurs.add(
        'Le carburant saisi (${Constantes.libelleCarburant(typeCarburant)}) '
        'ne correspond pas au véhicule '
        '(${Constantes.libelleCarburant(vehicule.carburant)}).',
      );
    }

    final doublon = await estDoublon(
      numeroBon: numeroBon,
      vehiculeId: vehicule.id!,
      dateHeure: dateHeure,
      litres: litres,
      montant: montant,
      saufId: saufId,
    );
    if (doublon) {
      erreurs.add(
        'Ce ticket semble déjà enregistré (même numéro de bon ou mêmes données).',
      );
    }

    return ResultatControle(erreurs: erreurs);
  }
}
