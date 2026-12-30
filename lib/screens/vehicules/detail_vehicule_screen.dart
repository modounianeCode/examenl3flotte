import 'package:material_ui/material_ui.dart';

import '../../database/bon_dao.dart';
import '../../database/conducteur_dao.dart';
import '../../database/station_dao.dart';
import '../../database/vehicule_dao.dart';
import '../../models/bon_carburant.dart';
import '../../models/conducteur.dart';
import '../../models/station.dart';
import '../../models/vehicule.dart';
import '../../utils/constantes.dart';
import '../../utils/formats.dart';
import '../../widgets/indicateur_chargement.dart';
import '../../widgets/message_erreur.dart';
import '../conducteurs/affectation_screen.dart';
import 'form_vehicule_screen.dart';

/// Détail d'un véhicule avec conducteur affecté et historique des pleins.
class DetailVehiculeScreen extends StatefulWidget {
  DetailVehiculeScreen({
    super.key,
    required this.vehiculeId,
    VehiculeDao? vehiculeDao,
    ConducteurDao? conducteurDao,
    StationDao? stationDao,
    BonDao? bonDao,
  }) : vehiculeDao = vehiculeDao ?? VehiculeDao(),
       conducteurDao = conducteurDao ?? ConducteurDao(),
       stationDao = stationDao ?? StationDao(),
       bonDao = bonDao ?? BonDao();

  final int vehiculeId;
  final VehiculeDao vehiculeDao;
  final ConducteurDao conducteurDao;
  final StationDao stationDao;
  final BonDao bonDao;

  @override
  State<DetailVehiculeScreen> createState() => _DetailVehiculeScreenState();
}

class _DetailVehiculeScreenState extends State<DetailVehiculeScreen> {
  Vehicule? _vehicule;
  Conducteur? _conducteur;
  List<BonCarburant> _bons = [];
  Map<int, Station> _stations = {};
  bool _chargement = true;
  String? _erreur;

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
      final vehicule = await widget.vehiculeDao.trouverParId(widget.vehiculeId);
      if (vehicule == null) {
        if (!mounted) return;
        setState(() {
          _erreur = 'Véhicule introuvable.';
          _chargement = false;
        });
        return;
      }

      final resultats = await Future.wait([
        widget.bonDao.lister(vehiculeId: widget.vehiculeId),
        widget.stationDao.lister(),
        widget.conducteurDao.lister(),
      ]);
      final bons = resultats[0] as List<BonCarburant>;
      final stations = resultats[1] as List<Station>;
      final conducteurs = resultats[2] as List<Conducteur>;

      Conducteur? conducteur;
      if (vehicule.conducteurId != null) {
        for (final element in conducteurs) {
          if (element.id == vehicule.conducteurId) {
            conducteur = element;
            break;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _vehicule = vehicule;
        _conducteur = conducteur;
        _bons = bons;
        _stations = {
          for (final station in stations)
            if (station.id != null) station.id!: station,
        };
        _chargement = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Impossible de charger le détail du véhicule.';
        _chargement = false;
      });
    }
  }

  Future<void> _modifier() async {
    final vehicule = _vehicule;
    if (vehicule == null) return;
    final enregistre = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FormVehiculeScreen(
          vehiculeDao: widget.vehiculeDao,
          vehicule: vehicule,
        ),
      ),
    );
    if (enregistre == true) await _charger();
  }

  Future<void> _gererAffectation() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AffectationScreen(
          vehiculeId: widget.vehiculeId,
          conducteurDao: widget.conducteurDao,
          vehiculeDao: widget.vehiculeDao,
        ),
      ),
    );
    await _charger();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final vehicule = _vehicule;

    return Scaffold(
      appBar: AppBar(
        title: Text(vehicule?.immatriculation ?? 'Détail du véhicule'),
        actions: [
          if (vehicule != null)
            IconButton(
              tooltip: 'Modifier',
              onPressed: _modifier,
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: _chargement
            ? const IndicateurChargement(message: 'Chargement du véhicule...')
            : _erreur != null && vehicule == null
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
                      const SizedBox(height: 12),
                    ],
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: scheme.primary.withValues(
                                    alpha: 0.12,
                                  ),
                                  child: Icon(
                                    Icons.local_shipping_outlined,
                                    color: scheme.primary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        vehicule!.immatriculation,
                                        style: theme.textTheme.titleLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                      Text(
                                        '${vehicule.marqueModele} • '
                                        '${Constantes.libelleTypeVehicule(vehicule.type)}',
                                        style: theme.textTheme.bodyMedium,
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    Constantes.libelleEtatVehicule(
                                      vehicule.etat,
                                    ),
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: scheme.onPrimaryContainer,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 28),
                            _LigneInfo(
                              icone: Icons.local_gas_station_outlined,
                              libelle: 'Carburant',
                              valeur: Constantes.libelleCarburant(
                                vehicule.carburant,
                              ),
                            ),
                            _LigneInfo(
                              icone: Icons.storage_outlined,
                              libelle: 'Capacité du réservoir',
                              valeur: Formats.litres(
                                vehicule.capaciteReservoir,
                              ),
                            ),
                            _LigneInfo(
                              icone: Icons.speed_outlined,
                              libelle: 'Kilométrage actuel',
                              valeur:
                                  '${Formats.nombre(vehicule.kilometrage.toInt())} km',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.person_outline,
                          color: scheme.primary,
                        ),
                        title: Text(
                          _conducteur?.nomComplet ?? 'Aucun conducteur affecté',
                        ),
                        subtitle: Text(
                          _conducteur == null
                              ? 'Affectez un conducteur à ce véhicule.'
                              : 'Conducteur actuellement affecté',
                        ),
                        trailing: TextButton(
                          onPressed: _gererAffectation,
                          child: const Text('Gérer'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _CarteStatistique(
                            libelle: 'Pleins',
                            valeur: '${_bons.length}',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CarteStatistique(
                            libelle: 'Litres',
                            valeur: Formats.litres(
                              _bons.fold<double>(
                                0,
                                (total, bon) => total + bon.litres,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CarteStatistique(
                            libelle: 'Dépenses',
                            valeur: Formats.fcfa(
                              _bons.fold<double>(
                                0,
                                (total, bon) => total + bon.montant,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Historique des pleins',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_bons.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'Aucun plein enregistré pour ce véhicule.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    else
                      ..._bons.map((bon) {
                        final station = _stations[bon.stationId];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: ListTile(
                              leading: Icon(
                                Icons.receipt_long_outlined,
                                color: scheme.primary,
                              ),
                              title: Text(
                                '${bon.numeroBon} • ${Formats.fcfa(bon.montant)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(Formats.dateHeure(bon.dateHeure)),
                                    Text(
                                      '${station?.nom ?? 'Station #${bon.stationId}'} • '
                                      '${Formats.litres(bon.litres)} • '
                                      '${Constantes.libelleStatut(bon.statut)}',
                                    ),
                                  ],
                                ),
                              ),
                              trailing: Text(
                                '${Formats.nombre(bon.kilometrage.toInt())} km',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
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

class _LigneInfo extends StatelessWidget {
  const _LigneInfo({
    required this.icone,
    required this.libelle,
    required this.valeur,
  });

  final IconData icone;
  final String libelle;
  final String valeur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icone, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(child: Text(libelle, style: theme.textTheme.bodyMedium)),
          Text(
            valeur,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CarteStatistique extends StatelessWidget {
  const _CarteStatistique({required this.libelle, required this.valeur});

  final String libelle;
  final String valeur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                valeur,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              libelle,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
