import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Ouvre les applications système (téléphone, e-mail, cartes) à partir des
/// coordonnées saisies dans l'application.
class Liens {
  Liens._();

  static String normaliserTelephone(String numero) {
    return numero.trim().replaceAll(RegExp(r'[^0-9+]'), '');
  }

  /// Lance l'application téléphone avec le numéro fourni.
  static Future<void> appeler(BuildContext context, String numero) async {
    final tel = normaliserTelephone(numero);
    if (tel.isEmpty) {
      _signaler(context, 'Numéro de téléphone indisponible.');
      return;
    }
    await _ouvrir(
      context,
      Uri(scheme: 'tel', path: tel),
      'Aucune application téléphone disponible.',
    );
  }

  /// Ouvre le client e-mail avec le destinataire (et un sujet facultatif).
  static Future<void> envoyerEmail(
    BuildContext context,
    String email, {
    String? sujet,
  }) async {
    final adresse = email.trim();
    if (adresse.isEmpty) {
      _signaler(context, 'Adresse e-mail indisponible.');
      return;
    }
    final uri = Uri(
      scheme: 'mailto',
      path: adresse,
      queryParameters: sujet == null || sujet.trim().isEmpty
          ? null
          : {'subject': sujet.trim()},
    );
    await _ouvrir(context, uri, 'Aucune application e-mail disponible.');
  }

  /// Ouvre une carte externe sur l'adresse fournie.
  static Future<void> ouvrirCarte(BuildContext context, String adresse) async {
    final requete = adresse.trim();
    if (requete.isEmpty) {
      _signaler(context, 'Adresse indisponible.');
      return;
    }
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': requete,
    });
    await _ouvrir(context, uri, 'Aucune application de cartes disponible.');
  }

  /// Ouvre une page web dans le navigateur.
  static Future<void> ouvrirSite(BuildContext context, String url) async {
    var texte = url.trim();
    if (texte.isEmpty) {
      _signaler(context, 'Adresse web indisponible.');
      return;
    }
    if (!texte.startsWith('http://') && !texte.startsWith('https://')) {
      texte = 'https://$texte';
    }
    final uri = Uri.tryParse(texte);
    if (uri == null) {
      _signaler(context, 'Adresse web invalide.');
      return;
    }
    await _ouvrir(context, uri, 'Aucun navigateur disponible.');
  }

  static Future<void> _ouvrir(
    BuildContext context,
    Uri uri,
    String messageEchec,
  ) async {
    var lance = false;
    try {
      lance = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      lance = false;
    }
    if (!lance && context.mounted) {
      _signaler(context, messageEchec);
    }
  }

  static void _signaler(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
