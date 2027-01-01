import 'package:material_ui/material_ui.dart';

import '../../database/station_dao.dart';
import '../../models/station.dart';
import '../../services/sync_service.dart';
import '../../widgets/champ_texte.dart';
import '../../widgets/message_erreur.dart';

/// Formulaire d'ajout ou de modification d'une station-service.
class FormStationScreen extends StatefulWidget {
  FormStationScreen({super.key, StationDao? stationDao, this.station})
      : stationDao = stationDao ?? StationDao();

  final StationDao stationDao;
  final Station? station;

  @override
  State<FormStationScreen> createState() => _FormStationScreenState();
}

class _FormStationScreenState extends State<FormStationScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomController;
  late final TextEditingController _villeController;
  late final TextEditingController _adresseController;
  late final TextEditingController _contactController;
  late bool _actif;

  bool _chargement = false;
  String? _erreur;

  bool get _estModification => widget.station != null;

  @override
  void initState() {
    super.initState();
    final station = widget.station;
    _nomController = TextEditingController(text: station?.nom ?? '');
    _villeController = TextEditingController(text: station?.ville ?? '');
    _adresseController = TextEditingController(text: station?.adresse ?? '');
    _contactController = TextEditingController(text: station?.contact ?? '');
    _actif = station?.actif ?? true;
  }

  @override
  void dispose() {
    _nomController.dispose();
    _villeController.dispose();
    _adresseController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  String? _obligatoire(String? valeur, String libelle) {
    if ((valeur ?? '').trim().isEmpty) return '$libelle est obligatoire.';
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
      final donnees = Station(
        id: widget.station?.id,
        nom: _nomController.text.trim(),
        ville: _villeController.text.trim(),
        adresse: _adresseController.text.trim(),
        contact: _contactController.text.trim(),
        actif: _actif,
      );

      if (_estModification) {
        await widget.stationDao.modifier(donnees);
      } else {
        await widget.stationDao.inserer(donnees);
      }
      SyncService.lancerEnArrierePlan();

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (erreur) {
      if (!mounted) return;
      setState(() {
        _erreur = _estModification
            ? 'Impossible de modifier la station. Réessayez.'
            : 'Impossible d\'ajouter la station. Réessayez.';
        _chargement = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_estModification ? 'Modifier la station' : 'Nouvelle station'),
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
                                controller: _nomController,
                                label: 'Nom de la station',
                                hint: 'Ex. Station Oasis Thiès',
                                prefixIcon: Icons.local_gas_station_outlined,
                                textCapitalization: TextCapitalization.words,
                                validator: (v) => _obligatoire(v, 'Le nom'),
                                enabled: !_chargement,
                              ),
                              const SizedBox(height: 14),
                              ChampTexte(
                                controller: _villeController,
                                label: 'Ville',
                                prefixIcon: Icons.location_city_outlined,
                                textCapitalization: TextCapitalization.words,
                                validator: (v) => _obligatoire(v, 'La ville'),
                                enabled: !_chargement,
                              ),
                              const SizedBox(height: 14),
                              ChampTexte(
                                controller: _adresseController,
                                label: 'Adresse / localisation',
                                prefixIcon: Icons.place_outlined,
                                textCapitalization: TextCapitalization.sentences,
                                validator: (v) => _obligatoire(v, 'L\'adresse'),
                                enabled: !_chargement,
                              ),
                              const SizedBox(height: 14),
                              ChampTexte(
                                controller: _contactController,
                                label: 'Contact (facultatif)',
                                hint: '+221 77 000 00 00',
                                prefixIcon: Icons.phone_outlined,
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.done,
                                enabled: !_chargement,
                                onFieldSubmitted: (_) => _enregistrer(),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: SwitchListTile(
                          title: const Text('Station active'),
                          subtitle: Text(
                            _actif
                                ? 'Proposée lors de la saisie des bons.'
                                : 'Masquée dans la saisie des bons.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          value: _actif,
                          onChanged: _chargement
                              ? null
                              : (valeur) => setState(() => _actif = valeur),
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _chargement ? null : _enregistrer,
                        child: _chargement
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5),
                              )
                            : Text(
                                _estModification
                                    ? 'Enregistrer les modifications'
                                    : 'Ajouter la station',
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
