import 'package:intl/intl.dart';

/// Fonctions de formatage des dates et des montants (FCFA).
class Formats {
  Formats._();

  static final DateFormat _dateHeure = DateFormat('dd/MM/yyyy HH:mm', 'fr_FR');
  static final DateFormat _date = DateFormat('dd/MM/yyyy', 'fr_FR');
  static final DateFormat _heure = DateFormat('HH:mm', 'fr_FR');
  static final DateFormat _moisAnnee = DateFormat('MMMM yyyy', 'fr_FR');
  static final NumberFormat _nombre = NumberFormat.decimalPattern('fr_FR');

  static String dateHeure(DateTime date) => _dateHeure.format(date);

  static String date(DateTime date) => _date.format(date);

  static String heure(DateTime date) => _heure.format(date);

  /// Exemple : « Décembre 2026 ».
  static String moisAnnee(DateTime date) {
    final texte = _moisAnnee.format(date);
    if (texte.isEmpty) return texte;
    return texte[0].toUpperCase() + texte.substring(1);
  }

  /// Nombre avec un nombre fixe de décimales et virgule française.
  static String decimal(double valeur, {int decimales = 1}) {
    return valeur.toStringAsFixed(decimales).replaceAll('.', ',');
  }

  static String nombre(num valeur) => _nombre.format(valeur);

  static String fcfa(num montant) => '${_nombre.format(montant)} FCFA';

  static String litres(num valeur) => '${_nombre.format(valeur)} L';

  /// Convertit un texte saisi au format français (virgule ou point).
  static double? versDouble(String texte) {
    final normalise = texte
        .replaceAll(RegExp(r'[\s\u00A0\u202F]'), '')
        .replaceAll(',', '.');
    if (normalise.isEmpty) return null;
    return double.tryParse(normalise);
  }
}
