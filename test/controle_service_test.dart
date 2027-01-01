import 'package:examenl3flotte/database/bon_dao.dart';
import 'package:examenl3flotte/models/vehicule.dart';
import 'package:examenl3flotte/services/controle_service.dart';
import 'package:examenl3flotte/utils/constantes.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeBonDao extends BonDao {
  _FakeBonDao({this.doublon = false});

  bool doublon;

  @override
  Future<bool> existeDoublon({
    required String numeroBon,
    required int vehiculeId,
    required DateTime dateHeure,
    required double litres,
    required double montant,
    int? saufId,
  }) async {
    return doublon;
  }
}

void main() {
  final vehicule = const Vehicule(
    id: 10,
    immatriculation: 'DK-4521-AB',
    marqueModele: 'Camion Actros',
    type: Constantes.typeCamion,
    carburant: Constantes.carburantGasoil,
    capaciteReservoir: 100,
    kilometrage: 100000,
    etat: Constantes.etatActif,
    conducteurId: 1,
  );

  group('Controles unitaires', () {
    final service = ControleService(bonDao: _FakeBonDao());

    test('montant cohérent avec tolérance', () {
      expect(
        service.montantCoherent(litres: 85, prixUnitaire: 755, montant: 64175),
        isTrue,
      );
      expect(
        service.montantCoherent(litres: 85, prixUnitaire: 755, montant: 60000),
        isFalse,
      );
    });

    test('capacité du réservoir respectée', () {
      expect(service.capaciteRespectee(litres: 85, capaciteReservoir: 100), isTrue);
      expect(service.capaciteRespectee(litres: 101, capaciteReservoir: 100), isFalse);
      expect(service.capaciteRespectee(litres: 0, capaciteReservoir: 100), isFalse);
    });

    test('kilométrage strictement croissant', () {
      expect(
        service.kilometrageCroissant(
          kilometrage: 100001,
          kilometragePrecedent: 100000,
        ),
        isTrue,
      );
      expect(
        service.kilometrageCroissant(
          kilometrage: 100000,
          kilometragePrecedent: 100000,
        ),
        isFalse,
      );
    });
  });

  group('ControleService.verifierBon', () {
    test('bon valide sans erreur', () async {
      final service = ControleService(bonDao: _FakeBonDao());
      final resultat = await service.verifierBon(
        numeroBon: 'BC-2026-0142',
        dateHeure: DateTime(2026, 12, 14, 8, 42),
        vehicule: vehicule,
        conducteurId: 1,
        stationId: 1,
        typeCarburant: Constantes.carburantGasoil,
        litres: 85,
        prixUnitaire: 755,
        montant: 64175,
        kilometrage: 105000,
      );
      expect(resultat.estValide, isTrue, reason: resultat.erreurs.join(' | '));
    });

    test('détecte montant incohérent, capacité et kilométrage', () async {
      final service = ControleService(bonDao: _FakeBonDao());
      final resultat = await service.verifierBon(
        numeroBon: 'BC-2026-0142',
        dateHeure: DateTime(2026, 12, 14, 8, 42),
        vehicule: vehicule,
        conducteurId: 1,
        stationId: 1,
        typeCarburant: Constantes.carburantGasoil,
        litres: 120,
        prixUnitaire: 755,
        montant: 1000,
        kilometrage: 90000,
      );
      expect(resultat.estValide, isFalse);
      expect(
        resultat.erreurs.any((e) => e.contains('Montant incohérent')),
        isTrue,
      );
      expect(
        resultat.erreurs.any((e) => e.contains('capacité du réservoir')),
        isTrue,
      );
      expect(
        resultat.erreurs.any((e) => e.contains('kilométrage précédent')),
        isTrue,
      );
    });

    test('détecte carburant incompatible et doublon', () async {
      final service = ControleService(bonDao: _FakeBonDao(doublon: true));
      final resultat = await service.verifierBon(
        numeroBon: 'BC-2026-0142',
        dateHeure: DateTime(2026, 12, 14, 8, 42),
        vehicule: vehicule,
        conducteurId: 1,
        stationId: 1,
        typeCarburant: Constantes.carburantSuper,
        litres: 50,
        prixUnitaire: 990,
        montant: 49500,
        kilometrage: 105000,
      );
      expect(
        resultat.erreurs.any((e) => e.contains('ne correspond pas au véhicule')),
        isTrue,
      );
      expect(
        resultat.erreurs.any((e) => e.contains('déjà enregistré')),
        isTrue,
      );
    });

    test('signale les champs obligatoires manquants', () async {
      final service = ControleService(bonDao: _FakeBonDao());
      final resultat = await service.verifierBon(
        numeroBon: ' ',
        dateHeure: DateTime(2026, 12, 14, 8, 42),
        vehicule: null,
        conducteurId: null,
        stationId: null,
        typeCarburant: '',
        litres: 0,
        prixUnitaire: 0,
        montant: 0,
        kilometrage: 0,
      );
      expect(resultat.erreurs.length, greaterThanOrEqualTo(8));
    });

    test('utilise le kilométrage précédent fourni en modification', () async {
      final service = ControleService(bonDao: _FakeBonDao());
      final resultat = await service.verifierBon(
        numeroBon: 'BC-2026-0142',
        dateHeure: DateTime(2026, 12, 14, 8, 42),
        vehicule: vehicule,
        conducteurId: 1,
        stationId: 1,
        typeCarburant: Constantes.carburantGasoil,
        litres: 85,
        prixUnitaire: 755,
        montant: 64175,
        kilometrage: 105000,
        kilometragePrecedent: 110000,
      );
      expect(
        resultat.erreurs.any((e) => e.contains('110')),
        isTrue,
      );
    });
  });
}
