import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../database/bon_dao.dart';
import '../../database/conducteur_dao.dart';
import '../../database/station_dao.dart';
import '../../database/vehicule_dao.dart';
import '../../models/bon_carburant.dart';
import '../../models/conducteur.dart';
import '../../models/station.dart';
import '../../models/utilisateur.dart';
import '../../models/vehicule.dart';
import '../../services/controle_service.dart';
import '../../services/sync_service.dart';
import '../../services/ocr_service.dart';
import '../../utils/constantes.dart';
import '../../utils/formats.dart';
import '../../widgets/champ_texte.dart';
import '../../widgets/indicateur_chargement.dart';
import '../../widgets/message_erreur.dart';

/// Formulaire de vérification / saisie manuelle d'un ticket.
/// Les champs détectés par OCR sont pré-remplis et modifiables.
class VerificationScreen extends StatefulWidget {
  VerificationScreen({
    super.key,
    this.imagePath,
    this.champs,
    this.bon,
    this.utilisateur,
    VehiculeDao? vehiculeDao,
    ConducteurDao? conducteurDao,
    StationDao? stationDao,
    BonDao? bonDao,
    this.controleService,
  }) : vehiculeDao = vehiculeDao ?? VehiculeDao(),
       conducteurDao = conducteurDao ?? ConducteurDao(),
       stationDao = stationDao ?? StationDao(),
       bonDao = bonDao ?? BonDao();

  final String? imagePath;
  final ChampsTicket? champs;

  /// Bon existant à modifier (null pour un nouveau bon).
  final BonCarburant? bon;

  /// Compte connecté : un Conducteur enregistre toujours pour lui-même.
  final Utilisateur? utilisateur;
  final VehiculeDao vehiculeDao;
  final ConducteurDao conducteurDao;
  final StationDao stationDao;
  final BonDao bonDao;
  final ControleService? controleService;

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  final _formKey = GlobalKey<FormState>();
  late final ControleService _controleService;
  late final TextEditingController _numeroBonController;
  late final TextEditingController _litresController;
  late final TextEditingController _prixController;
  late final TextEditingController _montantController;
  late final TextEditingController _kilometrageController;

  late DateTime _dateHeure;
  String _typeCarburant = Constantes.carburantGasoil;
  int? _vehiculeId;
  int? _conducteurId;
  int? _stationId;

  List<Vehicule> _vehicules = [];
  List<Conducteur> _conducteurs = [];
  List<Station> _stations = [];

  bool _chargementRefs = true;
  bool _enregistrement = false;
  bool _conducteurNonLie = false;
  String? _erreur;
  String _messageOcr = '';

  bool get _estModification => widget.bon != null;

  bool get _estConducteur =>
      widget.utilisateur?.role == Constantes.roleConducteur;

  Conducteur? get _conducteurSelectionne {
    for (final conducteur in _conducteurs) {
      if (conducteur.id == _conducteurId) return conducteur;
    }
    return null;
  }

  String? get _cheminImage => widget.imagePath ?? widget.bon?.cheminImage;

  @override
  void initState() {
    super.initState();
    _controleService =
        widget.controleService ?? ControleService(bonDao: widget.bonDao);
    final champs = widget.champs ?? ChampsTicket.vide();
    final bon = widget.bon;
    _numeroBonController = TextEditingController(
      text: bon?.numeroBon ?? champs.numeroBon ?? '',
    );
    _litresController = TextEditingController(
      text: _texteNombre(bon?.litres ?? champs.litres),
    );
    _prixController = TextEditingController(
      text: _texteNombre(bon?.prixUnitaire ?? champs.prixUnitaire),
    );
    _montantController = TextEditingController(
      text: _texteNombre(bon?.montant ?? champs.montant),
    );
    _kilometrageController = TextEditingController(
      text: _texteNombre(bon?.kilometrage ?? champs.kilometrage),
    );
    _dateHeure = bon?.dateHeure ?? champs.dateHeure ?? DateTime.now();
    _typeCarburant =
        bon?.typeCarburant ?? champs.carburant ?? Constantes.carburantGasoil;
    _chargerReferences();
  }

  @override
  void dispose() {
    _numeroBonController.dispose();
    _litresController.dispose();
    _prixController.dispose();
    _montantController.dispose();
    _kilometrageController.dispose();
    super.dispose();
  }

  String _texteNombre(double? valeur) {
    if (valeur == null) return '';
    if (valeur == valeur.roundToDouble()) return valeur.toStringAsFixed(0);
    var texte = valeur.toStringAsFixed(2);
    texte = texte.replaceFirst(RegExp(r'0+$'), '');
    if (texte.endsWith('.')) {
      texte = texte.substring(0, texte.length - 1);
    }
    return texte;
  }

  Future<void> _chargerReferences() async {
    try {
      final resultats = await Future.wait([
        widget.vehiculeDao.lister(),
        widget.conducteurDao.lister(),
        widget.stationDao.lister(inclureInactives: _estModification),
      ]);
      final vehicules = resultats[0] as List<Vehicule>;
      final conducteurs = resultats[1] as List<Conducteur>;
      final stations = resultats[2] as List<Station>;
      final champs = widget.champs ?? ChampsTicket.vide();
      final bon = widget.bon;

      // Un conducteur est toujours rattaché à sa propre fiche (par e-mail).
      Conducteur? conducteurCourant;
      if (_estConducteur) {
        final email = (widget.utilisateur?.email ?? '').trim().toLowerCase();
        if (email.isNotEmpty) {
          for (final conducteur in conducteurs) {
            if (conducteur.email.trim().toLowerCase() == email) {
              conducteurCourant = conducteur;
              break;
            }
          }
        }
      }
      final conducteurNonLie = _estConducteur && conducteurCourant == null;

      int? vehiculeId;
      int? conducteurId;
      int? stationId;
      var typeCarburant = champs.carburant ?? Constantes.carburantGasoil;

      if (bon != null) {
        vehiculeId = bon.vehiculeId;
        conducteurId = _estConducteur
            ? conducteurCourant?.id
            : bon.conducteurId;
        stationId = bon.stationId;
        typeCarburant = bon.typeCarburant;
      } else {
        vehiculeId = _chercherVehicule(champs, vehicules);
        conducteurId = _estConducteur
            ? conducteurCourant?.id
            : _chercherConducteur(champs, conducteurs);
        if (_estConducteur &&
            vehiculeId == null &&
            conducteurCourant?.id != null) {
          for (final vehicule in vehicules) {
            if (vehicule.conducteurId == conducteurCourant!.id) {
              vehiculeId = vehicule.id;
              break;
            }
          }
        }
        stationId = OcrService.deduireStationId(champs.texteBrut, stations);
        if (champs.carburant == null && vehiculeId != null) {
          for (final vehicule in vehicules) {
            if (vehicule.id == vehiculeId) {
              typeCarburant = vehicule.carburant;
              break;
            }
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _vehicules = vehicules;
        _conducteurs = conducteurs;
        _stations = stations;
        _vehiculeId = vehiculeId;
        _conducteurId = conducteurId;
        _conducteurNonLie = conducteurNonLie;
        _stationId = stationId;
        _typeCarburant = typeCarburant;
        _messageOcr = bon != null
            ? 'Modification du bon ${bon.numeroBon}.'
            : (champs.aDesDonnees
                  ? 'Champs pré-remplis par OCR. Vérifiez et corrigez-les avant d\'enregistrer.'
                  : 'Aucune donnée détectée automatiquement : saisissez les champs manuellement.');
        _chargementRefs = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur =
            'Impossible de charger les véhicules, conducteurs et stations.';
        _chargementRefs = false;
      });
    }
  }

  String _clePlaque(String valeur) {
    return OcrService.normaliser(valeur).replaceAll(' ', '');
  }

  int? _chercherVehicule(ChampsTicket champs, List<Vehicule> vehicules) {
    final plaque = _clePlaque(champs.immatriculation ?? '');
    if (plaque.isNotEmpty) {
      for (final vehicule in vehicules) {
        if (_clePlaque(vehicule.immatriculation) == plaque) {
          return vehicule.id;
        }
      }
    }
    final modele = OcrService.normaliser(champs.vehicule ?? '');
    if (modele.isNotEmpty) {
      for (final vehicule in vehicules) {
        final modeleVehicule = OcrService.normaliser(vehicule.marqueModele);
        if (modeleVehicule.isNotEmpty &&
            (modele.contains(modeleVehicule) ||
                modeleVehicule.contains(modele))) {
          return vehicule.id;
        }
      }
    }
    return null;
  }

  int? _chercherConducteur(ChampsTicket champs, List<Conducteur> conducteurs) {
    final texte = OcrService.normaliser(champs.conducteur ?? '');
    if (texte.isEmpty) return null;
    for (final conducteur in conducteurs) {
      final nom = OcrService.normaliser(conducteur.nom);
      final prenom = OcrService.normaliser(conducteur.prenom);
      if (nom.isNotEmpty &&
          prenom.isNotEmpty &&
          texte.contains(nom) &&
          texte.contains(prenom)) {
        return conducteur.id;
      }
    }
    return null;
  }

  Vehicule? _vehiculeSelectionne() {
    for (final vehicule in _vehicules) {
      if (vehicule.id == _vehiculeId) return vehicule;
    }
    return null;
  }

  Future<void> _choisirDate() async {
    final choisie = await showDatePicker(
      context: context,
      initialDate: _dateHeure,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (choisie == null || !mounted) return;
    setState(() {
      _dateHeure = DateTime(
        choisie.year,
        choisie.month,
        choisie.day,
        _dateHeure.hour,
        _dateHeure.minute,
      );
    });
  }

  Future<void> _choisirHeure() async {
    final choisie = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dateHeure),
    );
    if (choisie == null || !mounted) return;
    setState(() {
      _dateHeure = DateTime(
        _dateHeure.year,
        _dateHeure.month,
        _dateHeure.day,
        choisie.hour,
        choisie.minute,
      );
    });
  }

  String? _validerRequis(String? valeur, String libelle) {
    if ((valeur ?? '').trim().isEmpty) return '$libelle est obligatoire.';
    return null;
  }

  String? _validerNombre(String? valeur, String libelle) {
    final nombre = Formats.versDouble(valeur ?? '');
    if (nombre == null) return '$libelle invalide.';
    if (nombre <= 0) return '$libelle doit être supérieur à 0.';
    return null;
  }

  Future<void> _ouvrirImage() async {
    final chemin = _cheminImage;
    if (chemin == null) return;
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        backgroundColor: Colors.black,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.8,
                maxWidth: MediaQuery.of(context).size.width,
              ),
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Image.file(File(chemin), fit: BoxFit.contain),
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Fermer',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _enregistrer() async {
    if (_enregistrement || _chargementRefs || _conducteurNonLie) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _enregistrement = true;
      _erreur = null;
    });

    try {
      final vehicule = _vehiculeSelectionne();
      final litres = Formats.versDouble(_litresController.text) ?? 0;
      final prix = Formats.versDouble(_prixController.text) ?? 0;
      final montant = Formats.versDouble(_montantController.text) ?? 0;
      final kilometrage = Formats.versDouble(_kilometrageController.text) ?? 0;
      final numeroBon = _numeroBonController.text.trim().toUpperCase();

      double? kilometragePrecedent;
      if (_estModification) {
        kilometragePrecedent =
            await widget.bonDao.kilometrageMaxVehicule(
              vehicule!.id!,
              saufId: widget.bon!.id,
            ) ??
            0;
      }

      final resultat = await _controleService.verifierBon(
        numeroBon: numeroBon,
        dateHeure: _dateHeure,
        vehicule: vehicule,
        conducteurId: _conducteurId,
        stationId: _stationId,
        typeCarburant: _typeCarburant,
        litres: litres,
        prixUnitaire: prix,
        montant: montant,
        kilometrage: kilometrage,
        saufId: widget.bon?.id,
        kilometragePrecedent: kilometragePrecedent,
      );

      if (!resultat.estValide) {
        if (!mounted) return;
        setState(() {
          _erreur = resultat.erreurs.join('\n');
          _enregistrement = false;
        });
        return;
      }

      if (_estModification) {
        final misAJour = widget.bon!.copyWith(
          numeroBon: numeroBon,
          dateHeure: _dateHeure,
          vehiculeId: vehicule!.id!,
          conducteurId: _conducteurId!,
          stationId: _stationId!,
          typeCarburant: _typeCarburant,
          litres: litres,
          prixUnitaire: prix,
          montant: montant,
          kilometrage: kilometrage,
          statutSync: Constantes.syncEnAttente,
        );
        await widget.bonDao.modifier(misAJour);

        final maxi = await widget.bonDao.kilometrageMaxVehicule(vehicule.id!);
        if (maxi != null && maxi > 0 && maxi != vehicule.kilometrage) {
          await widget.vehiculeDao.mettreAJourKilometrage(vehicule.id!, maxi);
        }
      } else {
        final bon = BonCarburant(
          numeroBon: numeroBon,
          dateHeure: _dateHeure,
          vehiculeId: vehicule!.id!,
          conducteurId: _conducteurId!,
          stationId: _stationId!,
          typeCarburant: _typeCarburant,
          litres: litres,
          prixUnitaire: prix,
          montant: montant,
          kilometrage: kilometrage,
          statut: Constantes.statutEnAttente,
          cheminImage: widget.imagePath,
          statutSync: Constantes.syncEnAttente,
        );
        await widget.bonDao.inserer(bon);
        if (kilometrage > vehicule.kilometrage) {
          await widget.vehiculeDao.mettreAJourKilometrage(
            vehicule.id!,
            kilometrage,
          );
        }
      }

      SyncService.lancerEnArrierePlan();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _estModification
                ? 'Bon modifié avec succès.'
                : 'Bon enregistré : en attente de validation.',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (erreur) {
      if (!mounted) return;
      final message = erreur.toString().contains('UNIQUE')
          ? 'Ce numéro de bon existe déjà dans la base locale.'
          : 'Impossible d\'enregistrer le bon. Réessayez.';
      setState(() {
        _erreur = message;
        _enregistrement = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final champs = widget.champs;
    final vehiculeSelectionne = _vehiculeSelectionne();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _estModification ? 'Modifier le bon' : 'Vérifier le ticket',
        ),
      ),
      body: SafeArea(
        child: _chargementRefs
            ? const IndicateurChargement(
                message: 'Chargement des références...',
              )
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => FocusScope.of(context).unfocus(),
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_cheminImage != null) ...[
                              Card(
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: _ouvrirImage,
                                  child: Column(
                                    children: [
                                      Container(
                                        color: Colors.black,
                                        height: 170,
                                        width: double.infinity,
                                        child: Image.file(
                                          File(_cheminImage!),
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, _, _) =>
                                              const Center(
                                                child: Icon(
                                                  Icons.broken_image_outlined,
                                                  color: Colors.white70,
                                                ),
                                              ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.zoom_in, size: 18),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'Photo du ticket jointe au bon — toucher pour agrandir',
                                                style:
                                                    theme.textTheme.bodySmall,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (widget.bon == null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer.withValues(
                                    alpha: 0.6,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.auto_awesome,
                                      size: 20,
                                      color: scheme.onPrimaryContainer,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _messageOcr,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: scheme.onPrimaryContainer,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (widget.bon != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: scheme.secondaryContainer.withValues(
                                    alpha: 0.7,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.edit_outlined,
                                      size: 20,
                                      color: scheme.onSecondaryContainer,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Modification du bon ${widget.bon!.numeroBon}. '
                                        'Les contrôles sont rejoués avant l\'enregistrement.',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color:
                                                  scheme.onSecondaryContainer,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_conducteurNonLie) ...[
                              MessageErreur(
                                message:
                                    'Aucune fiche conducteur ne correspond à votre compte '
                                    '(${widget.utilisateur?.email ?? ''}). Demandez au '
                                    'gestionnaire de créer votre fiche avec cet e-mail '
                                    'pour enregistrer un bon.',
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_erreur != null) ...[
                              MessageErreur(message: _erreur),
                              const SizedBox(height: 12),
                            ],
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Informations du ticket',
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 14),
                                    ChampTexte(
                                      controller: _numeroBonController,
                                      label: 'Numéro du bon',
                                      hint: 'BC-2026-0142',
                                      prefixIcon: Icons.receipt_long_outlined,
                                      textCapitalization:
                                          TextCapitalization.characters,
                                      validator: (v) =>
                                          _validerRequis(v, 'Le numéro du bon'),
                                      enabled: !_enregistrement,
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: _enregistrement
                                                ? null
                                                : _choisirDate,
                                            icon: const Icon(
                                              Icons.calendar_today_outlined,
                                              size: 17,
                                            ),
                                            label: Text(
                                              Formats.date(_dateHeure),
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                  ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: _enregistrement
                                                ? null
                                                : _choisirHeure,
                                            icon: const Icon(
                                              Icons.access_time,
                                              size: 17,
                                            ),
                                            label: Text(
                                              Formats.heure(_dateHeure),
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    DropdownButtonFormField<int>(
                                      isExpanded: true,
                                      key: ValueKey(
                                        'station-${_stationId ?? 0}',
                                      ),
                                      initialValue: _stationId,
                                      decoration: const InputDecoration(
                                        labelText: 'Station-service',
                                        prefixIcon: Icon(
                                          Icons.local_gas_station_outlined,
                                        ),
                                      ),
                                      items: _stations
                                          .where((s) => s.id != null)
                                          .map(
                                            (station) => DropdownMenuItem(
                                              value: station.id,
                                              child: Text(
                                                '${station.nom} (${station.ville})',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          )
                                          .toList(),
                                      validator: (valeur) => valeur == null
                                          ? 'Sélectionnez une station.'
                                          : null,
                                      onChanged: _enregistrement
                                          ? null
                                          : (valeur) => setState(
                                              () => _stationId = valeur,
                                            ),
                                    ),
                                    const SizedBox(height: 14),
                                    DropdownButtonFormField<String>(
                                      isExpanded: true,
                                      key: ValueKey(
                                        'carburant-$_typeCarburant',
                                      ),
                                      initialValue: _typeCarburant,
                                      decoration: const InputDecoration(
                                        labelText: 'Type de carburant',
                                        prefixIcon: Icon(
                                          Icons.local_gas_station,
                                        ),
                                      ),
                                      items: Constantes.carburants
                                          .map(
                                            (carburant) => DropdownMenuItem(
                                              value: carburant,
                                              child: Text(
                                                Constantes.libelleCarburant(
                                                  carburant,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: _enregistrement
                                          ? null
                                          : (valeur) {
                                              if (valeur != null) {
                                                setState(
                                                  () => _typeCarburant = valeur,
                                                );
                                              }
                                            },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      _estConducteur
                                          ? 'Véhicule'
                                          : 'Véhicule et conducteur',
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 14),
                                    DropdownButtonFormField<int>(
                                      isExpanded: true,
                                      key: ValueKey(
                                        'vehicule-${_vehiculeId ?? 0}',
                                      ),
                                      initialValue: _vehiculeId,
                                      decoration: const InputDecoration(
                                        labelText: 'Véhicule',
                                        prefixIcon: Icon(
                                          Icons.local_shipping_outlined,
                                        ),
                                      ),
                                      items: _vehicules
                                          .where((v) => v.id != null)
                                          .map(
                                            (vehicule) => DropdownMenuItem(
                                              value: vehicule.id,
                                              child: Text(
                                                '${vehicule.immatriculation} — ${vehicule.marqueModele}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          )
                                          .toList(),
                                      validator: (valeur) => valeur == null
                                          ? 'Sélectionnez un véhicule.'
                                          : null,
                                      onChanged: _enregistrement
                                          ? null
                                          : (valeur) {
                                              setState(() {
                                                _vehiculeId = valeur;
                                                for (final vehicule
                                                    in _vehicules) {
                                                  if (vehicule.id == valeur) {
                                                    _typeCarburant =
                                                        vehicule.carburant;
                                                    break;
                                                  }
                                                }
                                              });
                                            },
                                    ),
                                    if (vehiculeSelectionne != null) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        'Réservoir : ${Formats.litres(vehiculeSelectionne.capaciteReservoir)} • '
                                        'Kilométrage actuel : ${Formats.nombre(vehiculeSelectionne.kilometrage.toInt())} km • '
                                        'Carburant : ${Constantes.libelleCarburant(vehiculeSelectionne.carburant)}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                    if (_estConducteur) ...[
                                      const SizedBox(height: 12),
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: scheme.surfaceContainerHighest
                                              .withValues(alpha: 0.6),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.person_outline,
                                              color: scheme.primary,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Conducteur',
                                                    style: theme
                                                        .textTheme
                                                        .labelMedium
                                                        ?.copyWith(
                                                          color: theme
                                                              .colorScheme
                                                              .onSurfaceVariant,
                                                        ),
                                                  ),
                                                  Text(
                                                    _conducteurSelectionne
                                                            ?.nomComplet ??
                                                        'Fiche conducteur introuvable',
                                                    style: theme
                                                        .textTheme
                                                        .bodyMedium
                                                        ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                  ),
                                                  Text(
                                                    'Vous enregistrez ce bon pour votre propre compte.',
                                                    style: theme
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color: theme
                                                              .colorScheme
                                                              .onSurfaceVariant,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ] else ...[
                                      const SizedBox(height: 14),
                                      DropdownButtonFormField<int>(
                                        isExpanded: true,
                                        key: ValueKey(
                                          'conducteur-${_conducteurId ?? 0}',
                                        ),
                                        initialValue: _conducteurId,
                                        decoration: const InputDecoration(
                                          labelText: 'Conducteur',
                                          prefixIcon: Icon(
                                            Icons.person_outline,
                                          ),
                                        ),
                                        items: _conducteurs
                                            .where((c) => c.id != null)
                                            .map(
                                              (conducteur) => DropdownMenuItem(
                                                value: conducteur.id,
                                                child: Text(
                                                  conducteur.nomComplet,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                        validator: (valeur) => valeur == null
                                            ? 'Sélectionnez un conducteur.'
                                            : null,
                                        onChanged: _enregistrement
                                            ? null
                                            : (valeur) => setState(
                                                () => _conducteurId = valeur,
                                              ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Quantités et montants',
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 14),
                                    ChampTexte(
                                      controller: _litresController,
                                      label: 'Litres',
                                      hint: '42,30',
                                      prefixIcon: Icons.opacity_outlined,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      validator: (v) => _validerNombre(
                                        v,
                                        'Quantité en litres',
                                      ),
                                      enabled: !_enregistrement,
                                    ),
                                    const SizedBox(height: 14),
                                    ChampTexte(
                                      controller: _prixController,
                                      label: 'Prix unitaire (FCFA/L)',
                                      hint: '990',
                                      prefixIcon: Icons.sell_outlined,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      validator: (v) =>
                                          _validerNombre(v, 'Le prix unitaire'),
                                      enabled: !_enregistrement,
                                    ),
                                    const SizedBox(height: 14),
                                    ChampTexte(
                                      controller: _montantController,
                                      label: 'Montant total (FCFA)',
                                      hint: '41877',
                                      prefixIcon: Icons.payments_outlined,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      validator: (v) =>
                                          _validerNombre(v, 'Le montant'),
                                      enabled: !_enregistrement,
                                    ),
                                    const SizedBox(height: 14),
                                    ChampTexte(
                                      controller: _kilometrageController,
                                      label: 'Kilométrage (km)',
                                      hint: '96750',
                                      prefixIcon: Icons.speed_outlined,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      textInputAction: TextInputAction.done,
                                      validator: (v) =>
                                          _validerNombre(v, 'Le kilométrage'),
                                      enabled: !_enregistrement,
                                      onFieldSubmitted: (_) => _enregistrer(),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Contrôles automatiques : montant ≈ litres × prix, '
                                      'litres ≤ capacité du réservoir, kilométrage croissant, '
                                      'anti-doublon.',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (widget.bon == null &&
                                champs != null &&
                                champs.texteBrut.trim().isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Card(
                                child: ExpansionTile(
                                  leading: const Icon(
                                    Icons.text_snippet_outlined,
                                  ),
                                  title: const Text('Texte reconnu par OCR'),
                                  childrenPadding: const EdgeInsets.fromLTRB(
                                    16,
                                    0,
                                    16,
                                    16,
                                  ),
                                  children: [
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: SelectableText(
                                        champs.texteBrut.trim(),
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              onPressed: _enregistrement || _conducteurNonLie
                                  ? null
                                  : _enregistrer,
                              icon: _enregistrement
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined),
                              label: Text(
                                _enregistrement
                                    ? 'Enregistrement...'
                                    : (_estModification
                                          ? 'Enregistrer les modifications'
                                          : 'Enregistrer le bon'),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _estModification
                                  ? 'Le bon modifié sera resynchronisé.'
                                  : 'Le bon est enregistré dans SQLite avec le statut '
                                        '« En attente de validation ».',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
