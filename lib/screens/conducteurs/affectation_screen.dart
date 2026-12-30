import 'package:material_ui/material_ui.dart';

import '../../database/conducteur_dao.dart';
import '../../database/vehicule_dao.dart';
import '../../models/affectation.dart';
import '../../models/conducteur.dart';
import '../../models/vehicule.dart';
import '../../services/sync_service.dart';
import '../../utils/formats.dart';
import '../../widgets/indicateur_chargement.dart';
import '../../widgets/message_erreur.dart';

/// Affectation d'un conducteur à un véhicule et historique des affectations.
/// S'ouvre soit depuis un conducteur (conducteurId), soit depuis un véhicule
/// (vehiculeId).
class AffectationScreen extends StatefulWidget {
  AffectationScreen({
    super.key,
    this.vehiculeId,
    this.conducteurId,
    ConducteurDao? conducteurDao,
    VehiculeDao? vehiculeDao,
  })  : assert(vehiculeId != null || conducteurId != null),
        conducteurDao = conducteurDao ?? ConducteurDao(),
        vehiculeDao = vehiculeDao ?? VehiculeDao();

  final int? vehiculeId;
  final int? conducteurId;
  final ConducteurDao conducteurDao;
  final VehiculeDao vehiculeDao;

  @override
  State<AffectationScreen> createState() => _AffectationScreenState();
}

class _AffectationScreenState extends State<AffectationScreen> {
  List<Vehicule> _vehicules = [];
  List<Conducteur> _conducteurs = [];
  List<Affectation> _historique = [];
  final Map<int, Vehicule> _vehiculesParId = {};
  final Map<int, Conducteur> _conducteursParId = {};

  int? _vehiculeSelectionne;
  int? _conducteurSelectionne;
  bool _chargement = true;
  bool _enregistrement = false;
  String? _erreur;

  bool get _contexteVehicule => widget.vehiculeId != null;
  bool get _contexteConducteur => widget.conducteurId != null;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() {
      _chargement = true;
      _erreur = null;
    });
    try {
      final resultats = await Future.wait([
        widget.vehiculeDao.lister(),
        widget.conducteurDao.lister(),
        widget.conducteurDao.historiqueAffectations(
          vehiculeId: widget.vehiculeId,
          conducteurId: widget.conducteurId,
        ),
      ]);
      final vehicules = resultats[0] as List<Vehicule>;
      final conducteurs = resultats[1] as List<Conducteur>;
      final historique = resultats[2] as List<Affectation>;

      _vehiculesParId
        ..clear()
        ..addEntries(
          vehicules.where((v) => v.id != null).map((v) => MapEntry(v.id!, v)),
        );
      _conducteursParId
        ..clear()
        ..addEntries(
          conducteurs
              .where((c) => c.id != null)
              .map((c) => MapEntry(c.id!, c)),
        );

      int? vehiculeSelectionne = widget.vehiculeId;
      int? conducteurSelectionne = widget.conducteurId;

      if (vehiculeSelectionne != null && conducteurSelectionne == null) {
        conducteurSelectionne = _vehiculesParId[vehiculeSelectionne]?.conducteurId;
        if (conducteurSelectionne == null) {
          final active = historique.where((a) => a.estActive);
          if (active.isNotEmpty) {
            conducteurSelectionne = active.first.conducteurId;
          }
        }
      } else if (conducteurSelectionne != null && vehiculeSelectionne == null) {
        for (final vehicule in vehicules) {
          if (vehicule.conducteurId == conducteurSelectionne) {
            vehiculeSelectionne = vehicule.id;
            break;
          }
        }
        if (vehiculeSelectionne == null) {
          final active = historique.where((a) => a.estActive);
          if (active.isNotEmpty) {
            vehiculeSelectionne = active.first.vehiculeId;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _vehicules = vehicules;
        _conducteurs = conducteurs;
        _historique = historique;
        _vehiculeSelectionne = vehiculeSelectionne;
        _conducteurSelectionne = conducteurSelectionne;
        _chargement = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Impossible de charger les affectations.';
        _chargement = false;
      });
    }
  }

  Future<void> _affecter() async {
    final vehiculeId = _vehiculeSelectionne;
    final conducteurId = _conducteurSelectionne;
    if (_enregistrement || vehiculeId == null || conducteurId == null) return;

    setState(() {
      _enregistrement = true;
      _erreur = null;
    });
    try {
      await widget.conducteurDao.affecter(
        vehiculeId: vehiculeId,
        conducteurId: conducteurId,
      );
      SyncService.lancerEnArrierePlan();
      if (!mounted) return;
      final vehicule = _vehiculesParId[vehiculeId];
      final conducteur = _conducteursParId[conducteurId];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${conducteur?.nomComplet ?? 'Conducteur'} affecté à '
            '${vehicule?.immatriculation ?? 'ce véhicule'}.',
          ),
        ),
      );
      await _charger();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Affectation impossible. Vérifiez les données puis réessayez.';
        _enregistrement = false;
      });
    }
  }

  Future<void> _terminer(Affectation affectation) async {
    if (affectation.id == null) return;
    final confirmation = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Terminer l\'affectation'),
        content: const Text(
          'Le conducteur sera détaché du véhicule à la date du jour. '
          'L\'historique est conservé.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Terminer'),
          ),
        ],
      ),
    );
    if (confirmation != true || !mounted) return;

    try {
      await widget.conducteurDao.terminerAffectation(affectation.id!);
      SyncService.lancerEnArrierePlan();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Affectation terminée.')),
      );
      await _charger();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible de terminer l\'affectation.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final conducteurFixe = _contexteConducteur && !_contexteVehicule
        ? _conducteursParId[widget.conducteurId]
        : null;
    final vehiculeFixe = _contexteVehicule && !_contexteConducteur
        ? _vehiculesParId[widget.vehiculeId]
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Affectations')),
      body: SafeArea(
        child: _chargement
            ? const IndicateurChargement(message: 'Chargement des affectations...')
            : _erreur != null && _vehicules.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          MessageErreur(message: _erreur),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _charger,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Réessayer'),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _charger,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (_erreur != null) ...[
                          MessageErreur(message: _erreur),
                          const SizedBox(height: 16),
                        ],
                        if (conducteurFixe != null || vehiculeFixe != null)
                          Card(
                            child: ListTile(
                              leading: Icon(
                                conducteurFixe != null
                                    ? Icons.person_outline
                                    : Icons.local_shipping_outlined,
                                color: scheme.primary,
                              ),
                              title: Text(
                                conducteurFixe != null
                                    ? conducteurFixe.nomComplet
                                    : vehiculeFixe!.immatriculation,
                              ),
                              subtitle: Text(
                                conducteurFixe != null
                                    ? (conducteurFixe.telephone.isEmpty
                                        ? 'Conducteur'
                                        : conducteurFixe.telephone)
                                    : '${vehiculeFixe!.marqueModele} • '
                                        '${vehiculeFixe.type}',
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Nouvelle affectation',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                if (!_contexteVehicule) ...[
                                  DropdownButtonFormField<int>(
                                    key: ValueKey(
                                      'vehicule-${_vehiculeSelectionne ?? 0}',
                                    ),
                                    initialValue: _vehiculeSelectionne,
                                    decoration: const InputDecoration(
                                      labelText: 'Véhicule',
                                      prefixIcon: Icon(Icons.local_shipping_outlined),
                                    ),
                                    items: _vehicules
                                        .where((v) => v.id != null)
                                        .map(
                                          (vehicule) => DropdownMenuItem(
                                            value: vehicule.id,
                                            child: Text(
                                              '${vehicule.immatriculation} — ${vehicule.marqueModele}',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: _enregistrement
                                        ? null
                                        : (valeur) => setState(
                                              () => _vehiculeSelectionne = valeur,
                                            ),
                                  ),
                                  const SizedBox(height: 14),
                                ],
                                if (!_contexteConducteur) ...[
                                  DropdownButtonFormField<int>(
                                    key: ValueKey(
                                      'conducteur-${_conducteurSelectionne ?? 0}',
                                    ),
                                    initialValue: _conducteurSelectionne,
                                    decoration: const InputDecoration(
                                      labelText: 'Conducteur',
                                      prefixIcon: Icon(Icons.person_outline),
                                    ),
                                    items: _conducteurs
                                        .where((c) => c.id != null)
                                        .map(
                                          (conducteur) => DropdownMenuItem(
                                            value: conducteur.id,
                                            child: Text(
                                              conducteur.nomComplet,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: _enregistrement
                                        ? null
                                        : (valeur) => setState(
                                              () => _conducteurSelectionne = valeur,
                                            ),
                                  ),
                                  const SizedBox(height: 14),
                                ],
                                Text(
                                  'L\'affectation en cours du véhicule ou du conducteur '
                                  'sera automatiquement clôturée et conservée dans l\'historique.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                FilledButton.icon(
                                  onPressed: _enregistrement ||
                                          _vehiculeSelectionne == null ||
                                          _conducteurSelectionne == null
                                      ? null
                                      : _affecter,
                                  icon: _enregistrement
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      : const Icon(Icons.link),
                                  label: const Text('Affecter'),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Historique des affectations',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (_historique.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              'Aucune affectation enregistrée.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.black54,
                              ),
                            ),
                          )
                        else
                          ..._historique.map((affectation) {
                            final vehicule =
                                _vehiculesParId[affectation.vehiculeId];
                            final conducteur =
                                _conducteursParId[affectation.conducteurId];
                            return Card(
                              child: ListTile(
                                leading: Icon(
                                  affectation.estActive
                                      ? Icons.link
                                      : Icons.link_off,
                                  color: affectation.estActive
                                      ? scheme.primary
                                      : Colors.grey,
                                ),
                                title: Text(
                                  '${vehicule?.immatriculation ?? 'Véhicule #${affectation.vehiculeId}'}'
                                  ' • ${conducteur?.nomComplet ?? 'Conducteur #${affectation.conducteurId}'}',
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Début : ${Formats.dateHeure(affectation.dateDebut)}',
                                      ),
                                      Text(
                                        affectation.dateFin == null
                                            ? 'Fin : en cours'
                                            : 'Fin : ${Formats.dateHeure(affectation.dateFin!)}',
                                        style: TextStyle(
                                          color: affectation.estActive
                                              ? Colors.green.shade700
                                              : null,
                                          fontWeight: affectation.estActive
                                              ? FontWeight.w600
                                              : null,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                trailing: affectation.estActive
                                    ? TextButton(
                                        onPressed: () => _terminer(affectation),
                                        child: const Text('Terminer'),
                                      )
                                    : null,
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
      ),
    );
  }
}
