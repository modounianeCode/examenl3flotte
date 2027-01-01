import 'package:material_ui/material_ui.dart';

import '../../database/vehicule_dao.dart';
import '../../models/vehicule.dart';
import '../../services/sync_service.dart';
import '../../utils/constantes.dart';
import '../../utils/formats.dart';
import '../../widgets/champ_texte.dart';
import '../../widgets/message_erreur.dart';

/// Formulaire d'ajout ou de modification d'un véhicule.
class FormVehiculeScreen extends StatefulWidget {
  FormVehiculeScreen({super.key, VehiculeDao? vehiculeDao, this.vehicule})
    : vehiculeDao = vehiculeDao ?? VehiculeDao();

  final VehiculeDao vehiculeDao;
  final Vehicule? vehicule;

  @override
  State<FormVehiculeScreen> createState() => _FormVehiculeScreenState();
}

class _FormVehiculeScreenState extends State<FormVehiculeScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _immatriculationController;
  late final TextEditingController _marqueModeleController;
  late final TextEditingController _capaciteController;
  late final TextEditingController _kilometrageController;

  late String _type;
  late String _carburant;
  late String _etat;
  bool _chargement = false;
  String? _erreur;

  bool get _estModification => widget.vehicule != null;

  @override
  void initState() {
    super.initState();
    final vehicule = widget.vehicule;
    _immatriculationController = TextEditingController(
      text: vehicule?.immatriculation ?? '',
    );
    _marqueModeleController = TextEditingController(
      text: vehicule?.marqueModele ?? '',
    );
    _capaciteController = TextEditingController(
      text: vehicule == null ? '' : Formats.nombre(vehicule.capaciteReservoir),
    );
    _kilometrageController = TextEditingController(
      text: vehicule == null ? '' : Formats.nombre(vehicule.kilometrage),
    );
    _type = vehicule?.type ?? Constantes.typeVoiture;
    _carburant = vehicule?.carburant ?? Constantes.carburantGasoil;
    _etat = vehicule?.etat ?? Constantes.etatActif;
  }

  @override
  void dispose() {
    _immatriculationController.dispose();
    _marqueModeleController.dispose();
    _capaciteController.dispose();
    _kilometrageController.dispose();
    super.dispose();
  }

  String? _obligatoire(String? valeur, String libelle) {
    if ((valeur ?? '').trim().isEmpty) return '$libelle est obligatoire.';
    return null;
  }

  String? _validerCapacite(String? valeur) {
    final nombre = Formats.versDouble(valeur ?? '');
    if (nombre == null) return 'Capacité invalide.';
    if (nombre <= 0) return 'La capacité doit être supérieure à 0.';
    return null;
  }

  String? _validerKilometrage(String? valeur) {
    final nombre = Formats.versDouble(valeur ?? '');
    if (nombre == null) return 'Kilométrage invalide.';
    if (nombre < 0) return 'Le kilométrage ne peut pas être négatif.';
    return null;
  }

  Future<void> _enregistrer() async {
    if (_chargement) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _chargement = true;
      _erreur = null;
    });

    try {
      final immatriculation = _immatriculationController.text
          .trim()
          .toUpperCase();
      final existe = await widget.vehiculeDao.existeImmatriculation(
        immatriculation,
        saufId: widget.vehicule?.id,
      );
      if (existe) {
        if (!mounted) return;
        setState(() {
          _erreur =
              'Cette immatriculation existe déjà : $immatriculation doit être unique.';
          _chargement = false;
        });
        return;
      }

      final donnees = Vehicule(
        id: widget.vehicule?.id,
        immatriculation: immatriculation,
        marqueModele: _marqueModeleController.text.trim(),
        type: _type,
        carburant: _carburant,
        capaciteReservoir: Formats.versDouble(_capaciteController.text) ?? 0,
        kilometrage: Formats.versDouble(_kilometrageController.text) ?? 0,
        etat: _etat,
        conducteurId: widget.vehicule?.conducteurId,
      );

      if (_estModification) {
        await widget.vehiculeDao.modifier(donnees);
      } else {
        await widget.vehiculeDao.inserer(donnees);
      }
      SyncService.lancerEnArrierePlan();

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = _estModification
            ? 'Impossible de modifier le véhicule. Réessayez.'
            : 'Impossible d\'ajouter le véhicule. Réessayez.';
        _chargement = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _estModification ? 'Modifier le véhicule' : 'Nouveau véhicule',
        ),
      ),
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusScope.of(context).unfocus(),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_erreur != null) ...[
                        MessageErreur(message: _erreur),
                        const SizedBox(height: 16),
                      ],
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            children: [
                              ChampTexte(
                                controller: _immatriculationController,
                                label: 'Immatriculation',
                                hint: 'DK-4521-AB',
                                prefixIcon: Icons.confirmation_number_outlined,
                                textCapitalization:
                                    TextCapitalization.characters,
                                validator: (v) =>
                                    _obligatoire(v, 'L\'immatriculation'),
                                enabled: !_chargement,
                              ),
                              const SizedBox(height: 14),
                              ChampTexte(
                                controller: _marqueModeleController,
                                label: 'Marque et modèle',
                                hint: 'Camion Actros',
                                prefixIcon: Icons.directions_car_outlined,
                                textCapitalization: TextCapitalization.words,
                                validator: (v) =>
                                    _obligatoire(v, 'La marque et le modèle'),
                                enabled: !_chargement,
                              ),
                              const SizedBox(height: 14),
                              DropdownButtonFormField<String>(
                                isExpanded: true,
                                key: ValueKey('type-$_type'),
                                initialValue: _type,
                                decoration: const InputDecoration(
                                  labelText: 'Type de véhicule',
                                  prefixIcon: Icon(Icons.category_outlined),
                                ),
                                items: Constantes.typesVehicule
                                    .map(
                                      (type) => DropdownMenuItem(
                                        value: type,
                                        child: Text(
                                          Constantes.libelleTypeVehicule(type),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: _chargement
                                    ? null
                                    : (valeur) {
                                        if (valeur != null) {
                                          setState(() => _type = valeur);
                                        }
                                      },
                              ),
                              const SizedBox(height: 14),
                              DropdownButtonFormField<String>(
                                isExpanded: true,
                                key: ValueKey('carburant-$_carburant'),
                                initialValue: _carburant,
                                decoration: const InputDecoration(
                                  labelText: 'Carburant compatible',
                                  prefixIcon: Icon(
                                    Icons.local_gas_station_outlined,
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
                                onChanged: _chargement
                                    ? null
                                    : (valeur) {
                                        if (valeur != null) {
                                          setState(() => _carburant = valeur);
                                        }
                                      },
                              ),
                              const SizedBox(height: 14),
                              ChampTexte(
                                controller: _capaciteController,
                                label: 'Capacité du réservoir (litres)',
                                hint: '120',
                                prefixIcon: Icons.storage_outlined,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                validator: _validerCapacite,
                                enabled: !_chargement,
                              ),
                              const SizedBox(height: 14),
                              ChampTexte(
                                controller: _kilometrageController,
                                label: 'Kilométrage actuel (km)',
                                hint: '184320',
                                prefixIcon: Icons.speed_outlined,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                validator: _validerKilometrage,
                                enabled: !_chargement,
                              ),
                              const SizedBox(height: 14),
                              DropdownButtonFormField<String>(
                                isExpanded: true,
                                key: ValueKey('etat-$_etat'),
                                initialValue: _etat,
                                decoration: const InputDecoration(
                                  labelText: 'État du véhicule',
                                  prefixIcon: Icon(Icons.build_outlined),
                                ),
                                items: Constantes.etatsVehicule
                                    .map(
                                      (etat) => DropdownMenuItem(
                                        value: etat,
                                        child: Text(
                                          Constantes.libelleEtatVehicule(etat),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: _chargement
                                    ? null
                                    : (valeur) {
                                        if (valeur != null) {
                                          setState(() => _etat = valeur);
                                        }
                                      },
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'L\'affectation d\'un conducteur se gère depuis l\'écran '
                        'détail du véhicule ou depuis la liste des conducteurs.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _chargement ? null : _enregistrer,
                        child: _chargement
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                ),
                              )
                            : Text(
                                _estModification
                                    ? 'Enregistrer les modifications'
                                    : 'Ajouter le véhicule',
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
