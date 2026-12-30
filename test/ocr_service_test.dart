import 'package:examenl3flotte/services/ocr_service.dart';
import 'package:examenl3flotte/utils/constantes.dart';
import 'package:examenl3flotte/utils/stations_initiales.dart';
import 'package:flutter_test/flutter_test.dart';

const _ticket1 = '''
STATION OASIS THIES
Route de Dakar, Thies
Tel: 33 951 00 00

TICKET DE CAISSE N° 004821
14/12/2026 08:42

Bon carb.: BC - 2026-0142
Vehicule : Camion Actros
Plaque : DK-4521-AB

Conducteur: Ibrahima SOW
Kilometrage: 184 320 km
Pompe : N 3

Produit : GASOIL

Quantite : 85.00 L
Prix unit.: 755 FCFA/L

TOTAL : 64 175 FCFA

Paiement : Carte flotte
''';

const _ticket2 = '''
STATION HORIZON MBOUR
Avenue Caroline Faye, Mbour
Tel: 33 957 11 22

TICKET DE CAISSE N° 017394
15/12/2026 14:15

Bon carb.: BC- 2026-0157
Vehicule : Camion Renault
Plaque : DK-7712-EF

Conducteur: Moussa FALL
Kilometrage: 251 604 km
Pompe : N1

Produit : GASOIL

Quantite : 120.00 L
Prix unit.: 755 FCFA/L

TOTAL : 90 600 FCFA
''';

const _ticket3 = '''
STATION TERANGA RUFISQUE
Route de Bargny, Rufisque
Tel: 33 836 44 55

TICKET DE CAISSE N° 009267
16/12/2026 17:30

Bon carb.: BC - 2026-0163
Vehicule : Toyota Hilux
Plaque : DK-8830-CD

Conducteur: Awa DIALLO
Kilometrage: 96 750 km
Pompe : N5

Produit : SUPER SANS PLOMB

Quantite : 42.30 L
Prix unit.: 990 FCFA/L

TOTAL : 41 877 FCFA
''';

void main() {
  final service = OcrService();

  group('OcrService.extraireChamps - tickets fournis', () {
    test('Ticket 1 - Station Oasis Thiès', () {
      final champs = service.extraireChamps(_ticket1);
      expect(champs.numeroBon, 'BC-2026-0142');
      expect(champs.dateHeure, DateTime(2026, 12, 14, 8, 42));
      expect(champs.vehicule, 'Camion Actros');
      expect(champs.immatriculation, 'DK-4521-AB');
      expect(champs.conducteur, 'Ibrahima SOW');
      expect(champs.kilometrage, 184320);
      expect(champs.carburant, Constantes.carburantGasoil);
      expect(champs.litres, closeTo(85, 0.001));
      expect(champs.prixUnitaire, closeTo(755, 0.001));
      expect(champs.montant, closeTo(64175, 0.001));
      expect(
        OcrService.deduireStationId(_ticket1, stationsInitiales),
        1,
      );
    });

    test('Ticket 2 - Station Horizon Mbour', () {
      final champs = service.extraireChamps(_ticket2);
      expect(champs.numeroBon, 'BC-2026-0157');
      expect(champs.dateHeure, DateTime(2026, 12, 15, 14, 15));
      expect(champs.vehicule, 'Camion Renault');
      expect(champs.immatriculation, 'DK-7712-EF');
      expect(champs.conducteur, 'Moussa FALL');
      expect(champs.kilometrage, 251604);
      expect(champs.carburant, Constantes.carburantGasoil);
      expect(champs.litres, closeTo(120, 0.001));
      expect(champs.prixUnitaire, closeTo(755, 0.001));
      expect(champs.montant, closeTo(90600, 0.001));
      expect(
        OcrService.deduireStationId(_ticket2, stationsInitiales),
        2,
      );
    });

    test('Ticket 3 - Station Teranga Rufisque', () {
      final champs = service.extraireChamps(_ticket3);
      expect(champs.numeroBon, 'BC-2026-0163');
      expect(champs.dateHeure, DateTime(2026, 12, 16, 17, 30));
      expect(champs.vehicule, 'Toyota Hilux');
      expect(champs.immatriculation, 'DK-8830-CD');
      expect(champs.conducteur, 'Awa DIALLO');
      expect(champs.kilometrage, 96750);
      expect(champs.carburant, Constantes.carburantSuper);
      expect(champs.litres, closeTo(42.30, 0.001));
      expect(champs.prixUnitaire, closeTo(990, 0.001));
      expect(champs.montant, closeTo(41877, 0.001));
      expect(
        OcrService.deduireStationId(_ticket3, stationsInitiales),
        3,
      );
    });
  });

  group('OcrService - tolérance aux erreurs OCR', () {
    test('accepte virgule décimale, accents et libellés alternatifs', () {
      const texte = '''
Véhicule: Toyota Hilux
Plaque : DK 8830 CD
Conducteur : Awa DIALLO
Kilométrage : 96 750,5 km
Produit : Super sans plomb
Quantité : 42,30 L
Prix unitaire : 990 FCFA/L
Montant total : 41 877 FCFA
''';
      final champs = service.extraireChamps(texte);
      expect(champs.immatriculation, 'DK-8830-CD');
      expect(champs.kilometrage, 96750.5);
      expect(champs.carburant, Constantes.carburantSuper);
      expect(champs.litres, closeTo(42.30, 0.001));
      expect(champs.prixUnitaire, closeTo(990, 0.001));
      expect(champs.montant, closeTo(41877, 0.001));
    });

    test('retourne des champs vides sans lever d\'exception', () {
      final champs = service.extraireChamps('Texte illisible');
      expect(champs.aDesDonnees, isFalse);
      expect(champs.numeroBon, isNull);
      expect(champs.dateHeure, isNull);
      expect(champs.litres, isNull);
      expect(champs.montant, isNull);
    });

    test('normalisation du texte', () {
      expect(
        OcrService.normaliser('Station Oasis Thiès — GASOIL'),
        'station oasis thies gasoil',
      );
    });
  });
}
