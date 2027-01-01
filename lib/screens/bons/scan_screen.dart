import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../models/utilisateur.dart';
import '../../services/ocr_service.dart';
import '../../utils/theme.dart';
import '../../widgets/message_erreur.dart';
import 'verification_screen.dart';

/// Écran de scan : caméra ou galerie, aperçu de l'image, puis OCR.
class ScanScreen extends StatefulWidget {
  ScanScreen({
    super.key,
    this.utilisateur,
    ImagePicker? imagePicker,
    OcrService? ocrService,
  }) : imagePicker = imagePicker ?? ImagePicker(),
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
    final dossierImages = Directory(
      p.join(dossierDocuments.path, 'bons_images'),
    );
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
        _erreur = 'La lecture OCR a échoué. Vous pouvez réessayer ou saisir le ticket manuellement.';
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            if (_erreur != null) ...[
              MessageErreur(message: _erreur),
              const SizedBox(height: 14),
            ],
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppTheme.accentCarburantClair,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '1',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: AppTheme.alerte,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Photographiez le ticket',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_imageEnCours)
                    const SizedBox(
                      height: 210,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (chemin != null)
                    Container(
                      color: const Color(0xFF10201D),
                      height: 260,
                      width: double.infinity,
                      child: Image.file(
                        File(chemin),
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Center(
                          child: Text(
                            'Image introuvable',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      height: 170,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.document_scanner_outlined,
                            size: 46,
                            color: scheme.primary,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Aucune photo sélectionnée',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: chemin == null
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              FilledButton.icon(
                                onPressed: occupe
                                    ? null
                                    : () => _choisirImage(ImageSource.camera),
                                icon: const Icon(Icons.camera_alt_outlined),
                                label: const Text('Prendre une photo'),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: occupe
                                    ? null
                                    : () => _choisirImage(ImageSource.gallery),
                                icon: const Icon(Icons.photo_library_outlined),
                                label: const Text('Choisir dans la galerie'),
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: occupe
                                      ? null
                                      : () => _choisirImage(ImageSource.camera),
                                  icon: const Icon(
                                    Icons.camera_alt_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Reprendre'),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: occupe
                                      ? null
                                      : () =>
                                            _choisirImage(ImageSource.gallery),
                                  icon: const Icon(
                                    Icons.photo_library_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Galerie'),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppTheme.accentCarburantClair,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '2',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: AppTheme.alerte,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Lisez ou saisissez le bon',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Le texte du ticket est lu par OCR, puis vous vérifiez '
                      'et corrigez chaque champ avant l\'enregistrement.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (chemin != null) ...[
                      FilledButton.icon(
                        onPressed: occupe ? null : _lancerOcr,
                        icon: _ocrEnCours
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.text_snippet_outlined),
                        label: Text(
                          _ocrEnCours
                              ? 'Lecture du ticket en cours...'
                              : 'Lire le ticket (OCR)',
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    OutlinedButton.icon(
                      onPressed: occupe ? null : _saisieManuelle,
                      icon: const Icon(Icons.edit_note),
                      label: Text(
                        chemin != null
                            ? 'Saisir manuellement'
                            : 'Saisie manuelle sans photo',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lightbulb_outline,
                    size: 20,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pour une lecture fiable : posez le ticket à plat, '
                      'évitez les ombres et cadrez tout le texte.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
