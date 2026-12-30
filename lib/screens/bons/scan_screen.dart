import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../models/utilisateur.dart';
import '../../services/ocr_service.dart';
import '../../widgets/message_erreur.dart';
import 'verification_screen.dart';

/// Écran de scan : caméra ou galerie, aperçu de l'image, puis OCR.
class ScanScreen extends StatefulWidget {
  ScanScreen({
    super.key,
    this.utilisateur,
    ImagePicker? imagePicker,
    OcrService? ocrService,
  })  : imagePicker = imagePicker ?? ImagePicker(),
        ocrService = ocrService ?? OcrService();

  final Utilisateur? utilisateur;
  final ImagePicker imagePicker;
  final OcrService ocrService;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  String? _cheminImage;
  String? _erreur;
  bool _imageEnCours = false;
  bool _ocrEnCours = false;

  Future<void> _choisirImage(ImageSource source) async {
    if (_imageEnCours || _ocrEnCours) return;
    setState(() {
      _imageEnCours = true;
      _erreur = null;
    });
    try {
      final fichier = await widget.imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 2200,
        imageQuality: 85,
      );
      if (fichier == null) {
        if (mounted) setState(() => _imageEnCours = false);
        return;
      }
      final destination = await _sauvegarderImage(fichier);
      if (!mounted) return;
      setState(() {
        _cheminImage = destination;
        _imageEnCours = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = source == ImageSource.camera
            ? 'Impossible d\'ouvrir la caméra. Vérifiez l\'autorisation caméra de l\'application.'
            : 'Impossible d\'accéder à la galerie. Vérifiez l\'autorisation photos.';
        _imageEnCours = false;
      });
    }
  }

  /// Copie l'image dans un dossier durable de l'application.
  Future<String> _sauvegarderImage(XFile fichier) async {
    final dossierDocuments = await getApplicationDocumentsDirectory();
    final dossierImages =
        Directory(p.join(dossierDocuments.path, 'bons_images'));
    if (!await dossierImages.exists()) {
      await dossierImages.create(recursive: true);
    }
    var extension = p.extension(fichier.path).toLowerCase();
    if (extension.isEmpty) extension = '.jpg';
    final nom = 'ticket_${DateTime.now().millisecondsSinceEpoch}$extension';
    final destination = p.join(dossierImages.path, nom);
    await File(fichier.path).copy(destination);
    return destination;
  }

  Future<void> _lancerOcr() async {
    final chemin = _cheminImage;
    if (chemin == null || _ocrEnCours || _imageEnCours) return;

    setState(() {
      _ocrEnCours = true;
      _erreur = null;
    });

    try {
      final champs = await widget.ocrService.analyser(chemin);
      if (!mounted) return;
      final enregistre = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => VerificationScreen(
            imagePath: chemin,
            champs: champs,
            utilisateur: widget.utilisateur,
          ),
        ),
      );
      if (enregistre == true && mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur =
            'La lecture OCR a échoué. Vous pouvez réessayer ou saisir le ticket manuellement.';
      });
    } finally {
      if (mounted) setState(() => _ocrEnCours = false);
    }
  }

  Future<void> _saisieManuelle() async {
    if (_ocrEnCours || _imageEnCours) return;
    final enregistre = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VerificationScreen(
          imagePath: _cheminImage,
          champs: ChampsTicket.vide(),
          utilisateur: widget.utilisateur,
        ),
      ),
    );
    if (enregistre == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final chemin = _cheminImage;
    final occupe = _imageEnCours || _ocrEnCours;

    return Scaffold(
      appBar: AppBar(title: const Text('Scanner un ticket')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.document_scanner_outlined, color: scheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Photographiez le ticket de carburant ou choisissez une image. '
                        'Le texte est lu par OCR, puis vous vérifiez et corrigez les champs avant d\'enregistrer.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_erreur != null) ...[
              const SizedBox(height: 16),
              MessageErreur(message: _erreur),
            ],
            const SizedBox(height: 16),
            if (_imageEnCours)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (chemin != null) ...[
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Container(
                      color: Colors.black,
                      constraints: const BoxConstraints(maxHeight: 360),
                      width: double.infinity,
                      child: Image.file(
                        File(chemin),
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const SizedBox(
                          height: 180,
                          child: Center(
                            child: Text(
                              'Image introuvable',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: occupe
                                  ? null
                                  : () => _choisirImage(ImageSource.camera),
                              icon: const Icon(Icons.camera_alt_outlined),
                              label: const Text('Reprendre'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: occupe
                                  ? null
                                  : () => _choisirImage(ImageSource.gallery),
                              icon: const Icon(Icons.photo_library_outlined),
                              label: const Text('Galerie'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: occupe ? null : _lancerOcr,
                icon: _ocrEnCours
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      )
                    : const Icon(Icons.text_snippet_outlined),
                label: Text(
                  _ocrEnCours
                      ? 'Lecture du ticket en cours...'
                      : 'Lire le ticket (OCR)',
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: occupe ? null : _saisieManuelle,
                icon: const Icon(Icons.edit_note),
                label: const Text('Saisir manuellement'),
              ),
            ] else ...[
              FilledButton.icon(
                onPressed: occupe
                    ? null
                    : () => _choisirImage(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Prendre une photo'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: occupe
                    ? null
                    : () => _choisirImage(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Choisir dans la galerie'),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: occupe ? null : _saisieManuelle,
                icon: const Icon(Icons.edit_note),
                label: const Text('Saisie manuelle sans photo'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
