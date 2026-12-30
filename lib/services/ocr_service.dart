import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../models/station.dart';
import '../utils/constantes.dart';

/// Champs extraits d'un ticket de carburant par OCR (ou vide pour la saisie
/// manuelle). Aucune valeur n'est enregistrée sans validation de l'utilisateur.
class ChampsTicket {
  const ChampsTicket({
    this.numeroBon,
    this.dateHeure,
    this.vehicule,
    this.immatriculation,
    this.conducteur,
    this.kilometrage,
    this.carburant,
    this.litres,
    this.prixUnitaire,
    this.montant,
    this.texteBrut = '',
  });

  final String? numeroBon;
  final DateTime? dateHeure;
  final String? vehicule;
  final String? immatriculation;
  final String? conducteur;
  final double? kilometrage;
  final String? carburant;
  final double? litres;
  final double? prixUnitaire;
  final double? montant;
  final String texteBrut;

  factory ChampsTicket.vide() => const ChampsTicket();

  bool get aDesDonnees =>
      numeroBon != null ||
      dateHeure != null ||
      immatriculation != null ||
      litres != null ||
      prixUnitaire != null ||
      montant != null;
}

/// Lecture OCR des tickets (Google ML Kit) et extraction des champs.
class OcrService {
  OcrService({this.recognizer});

  final TextRecognizer? recognizer;

  /// Lit le texte d'une image avec ML Kit (texte latin).
  Future<String> reconnaitreTexte(String cheminImage) async {
    final recognizer =
        this.recognizer ?? TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final image = InputImage.fromFilePath(cheminImage);
      final resultat = await recognizer.processImage(image);
      return resultat.text;
    } finally {
      if (this.recognizer == null) {
        await recognizer.close();
      }
    }
  }

  /// Lit l'image puis extrait les champs du ticket.
  Future<ChampsTicket> analyser(String cheminImage) async {
    final texte = await reconnaitreTexte(cheminImage);
    return extraireChamps(texte);
  }

  /// Extrait les champs à partir du texte brut reconnu.
  /// Tolère les erreurs courantes d'OCR (accents, ponctuation, casse).
  ChampsTicket extraireChamps(String texte) {
    final numeroBon = _extraireNumeroBon(texte);
    final dateHeure = _extraireDateHeure(texte);
    final immatriculation = _extraireImmatriculation(texte);
    final vehicule = _extraireValeur(texte, r'V[eé]hicule');
    final conducteur = _extraireValeur(texte, r'Conducteur');
    final kilometrage = _versNombre(
      _extraireValeur(texte, r'Kilom[eé]trage'),
    );
    final carburant = _extraireCarburant(texte);
    final litres = _versNombre(
      _extraireValeur(texte, r'Quantit[eé]') ?? _extraireLigneQuantite(texte),
    );
    final prixUnitaire = _versNombre(
      _extraireValeur(texte, r'Prix\s*unit\w*'),
    );
    final montant = _versNombre(
      _extraireValeur(texte, r'TOTAL|Montant\s*total'),
    );

    return ChampsTicket(
      numeroBon: numeroBon,
      dateHeure: dateHeure,
      vehicule: vehicule,
      immatriculation: immatriculation,
      conducteur: conducteur,
      kilometrage: kilometrage,
      carburant: carburant,
      litres: litres,
      prixUnitaire: prixUnitaire,
      montant: montant,
      texteBrut: texte,
    );
  }

  String? _extraireValeur(String texte, String motifLabel) {
    final regex = RegExp(
      '^\\s*(?:$motifLabel)\\s*[:;.\\-]*\\s*(.+?)\\s*\$',
      multiLine: true,
      caseSensitive: false,
    );
    final match = regex.firstMatch(texte);
    final valeur = match?.group(1)?.trim();
    if (valeur == null || valeur.isEmpty) return null;
    return valeur;
  }

  String? _extraireLigneQuantite(String texte) {
    final regex = RegExp(
      r'([0-9]+(?:[.,][0-9]+)?)\s*(?:L|litres?)\b',
      caseSensitive: false,
    );
    return regex.firstMatch(texte)?.group(1);
  }

  String? _extraireNumeroBon(String texte) {
    final valeur = _extraireValeur(texte, r'Bon\s*carb\w*');
    if (valeur == null) return null;

    final match = RegExp(
      r'([A-Za-z]{2,5})\s*[-\s]\s*(\d{3,6})\s*[-\s]\s*(\d{2,6})',
    ).firstMatch(valeur);
    if (match != null) {
      return '${match.group(1)}-${match.group(2)}-${match.group(3)}'
          .toUpperCase();
    }

    var secours = valeur.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9\-]'), '');
    while (secours.endsWith('-')) {
      secours = secours.substring(0, secours.length - 1);
    }
    return secours.isEmpty ? null : secours;
  }

  DateTime? _extraireDateHeure(String texte) {
    final regex = RegExp(
      r'(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})[^\d\n]{1,9}(\d{1,2})\s*[:hH]\s*(\d{2})',
    );
    final match = regex.firstMatch(texte);
    if (match == null) return null;
    final jour = int.tryParse(match.group(1)!);
    final mois = int.tryParse(match.group(2)!);
    final annee = int.tryParse(match.group(3)!);
    final heure = int.tryParse(match.group(4)!);
    final minute = int.tryParse(match.group(5)!);
    if (jour == null ||
        mois == null ||
        annee == null ||
        heure == null ||
        minute == null) {
      return null;
    }
    if (mois < 1 || mois > 12 || jour < 1 || jour > 31) return null;
    if (heure < 0 || heure > 23 || minute < 0 || minute > 59) return null;
    return DateTime(annee, mois, jour, heure, minute);
  }

  String? _extraireImmatriculation(String texte) {
    final valeur = _extraireValeur(texte, r'Plaque');
    if (valeur == null) return null;
    final match = RegExp(
      r'([A-Za-z]{2,3})\s*[- ]?\s*(\d{3,4})\s*[- ]?\s*([A-Za-z]{2,3})',
    ).firstMatch(valeur);
    if (match != null) {
      return '${match.group(1)}-${match.group(2)}-${match.group(3)}'
          .toUpperCase();
    }
    final secours = valeur.replaceAll(' ', '').toUpperCase();
    return secours.isEmpty ? null : secours;
  }

  String? _extraireCarburant(String texte) {
    final valeur = _extraireValeur(texte, r'Produit');
    final normalise = normaliser(valeur ?? texte);
    if (normalise.contains('gasoil') || normalise.contains('diesel')) {
      return Constantes.carburantGasoil;
    }
    if (normalise.contains('super') || normalise.contains('essence')) {
      return Constantes.carburantSuper;
    }
    return null;
  }

  double? _versNombre(String? valeur) {
    if (valeur == null) return null;
    final match = RegExp(r'[0-9][0-9\s\u00A0\u202F.,]*').firstMatch(valeur);
    if (match == null) return null;
    var nombre = match.group(0)!;
    nombre = nombre.replaceAll(RegExp(r'[\s\u00A0\u202F]'), '');
    while (nombre.endsWith('.') || nombre.endsWith(',')) {
      nombre = nombre.substring(0, nombre.length - 1);
    }
    if (nombre.contains(',') && nombre.contains('.')) {
      nombre = nombre.replaceAll(',', '');
    } else {
      nombre = nombre.replaceAll(',', '.');
    }
    return double.tryParse(nombre);
  }

  /// Déduit la station correspondant au texte du ticket (nom, ville, adresse).
  static int? deduireStationId(String texte, List<Station> stations) {
    final texteNormalise = normaliser(texte);
    if (texteNormalise.isEmpty) return null;

    int? meilleurId;
    var meilleurScore = 0;

    for (final station in stations) {
      if (station.id == null) continue;
      var score = 0;

      final nomNormalise = normaliser(station.nom);
      final nomSansStation =
          nomNormalise.replaceFirst(RegExp(r'^station\s+'), '');
      if (nomNormalise.isNotEmpty && texteNormalise.contains(nomNormalise)) {
        score += 10;
      } else {
        for (final mot in nomSansStation.split(' ')) {
          if (mot.length >= 4 && texteNormalise.contains(mot)) score += 2;
        }
      }

      final villeNormalisee = normaliser(station.ville);
      if (villeNormalisee.isNotEmpty &&
          texteNormalise.contains(villeNormalisee)) {
        score += 4;
      }

      final adresseNormalisee = normaliser(station.adresse);
      if (adresseNormalisee.isNotEmpty &&
          texteNormalise.contains(adresseNormalisee)) {
        score += 6;
      }

      if (score > meilleurScore) {
        meilleurScore = score;
        meilleurId = station.id;
      }
    }

    return meilleurScore >= 4 ? meilleurId : null;
  }

  /// Normalise un texte : minuscules, sans accents ni ponctuation.
  static String normaliser(String texte) {
    final buffer = StringBuffer();
    for (final rune in texte.toLowerCase().runes) {
      final caractere = String.fromCharCode(rune);
      final remplacement = _sansAccent[caractere];
      if (remplacement != null) {
        buffer.write(remplacement);
      } else if (RegExp(r'[a-z0-9]').hasMatch(caractere)) {
        buffer.write(caractere);
      } else {
        buffer.write(' ');
      }
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static const Map<String, String> _sansAccent = {
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'á': 'a',
    'ã': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'î': 'i',
    'ï': 'i',
    'í': 'i',
    'ì': 'i',
    'ô': 'o',
    'ö': 'o',
    'ó': 'o',
    'ò': 'o',
    'õ': 'o',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ú': 'u',
    'ç': 'c',
    'ñ': 'n',
    'œ': 'oe',
    'æ': 'ae',
    'ÿ': 'y',
  };
}
