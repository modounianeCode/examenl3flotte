import 'package:material_ui/material_ui.dart';

import '../../database/conducteur_dao.dart';
import '../../database/vehicule_dao.dart';
import '../../models/conducteur.dart';
import '../../models/vehicule.dart';
import '../../services/sync_service.dart';
import '../../utils/constantes.dart';
import '../../utils/formats.dart';
import '../../widgets/indicateur_chargement.dart';
import '../../widgets/message_erreur.dart';
import 'detail_vehicule_screen.dart';
import 'form_vehicule_screen.dart';

/// Liste des véhicules avec recherche, ajout, modification et suppression.
class ListeVehiculesScreen extends StatefulWidget {
  ListeVehiculesScreen({
    super.key,
    VehiculeDao? vehiculeDao,
    ConducteurDao? conducteurDao,
  })  : vehiculeDao = vehiculeDao ?? VehiculeDao(),
        conducteurDao = conducteurDao ?? ConducteurDao();

  final VehiculeDao vehiculeDao;
  final ConducteurDao conducteurDao;

  @override
  State<ListeVehiculesScreen> createState() => _ListeVehiculesScreenState();
}

class _ListeVehiculesScreenState extends State<ListeVehiculesScreen> {
  final _rechercheController = TextEditingController();

  List<Vehicule> _vehicules = [];
  Map<int, Conducteur> _conducteurs = {};
  bool _chargement = true;
  String? _erreur;
  bool _actionEnCours = false;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    _rechercheController.dispose();
    super.dispose();
  }

  List<Vehicule> get _vehiculesFiltres {
    final terme = _rechercheController.text.trim().toLowerCase();
    if (terme.isEmpty) return _vehicules;
    return _vehicules.where((vehicule) {
      final conducteur = vehicule.conducteurId == null
          ? null
          : _conducteurs[vehicule.conducteurId];
      final nomConducteur = conducteur?.nomComplet.toLowerCase() ?? '';
      return vehicule.immatriculation.toLowerCase().contains(terme) ||
          vehicule.marqueModele.toLowerCase().contains(terme) ||
          nomConducteur.contains(terme);
    }).toList();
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
      ]);
      final vehicules = resultats[0] as List<Vehicule>;
      final conducteurs = resultats[1] as List<Conducteur>;
      if (!mounted) return;
      setState(() {
        _vehicules = vehicules;
        _conducteurs = {
          for (final conducteur in conducteurs)
            if (conducteur.id != null) conducteur.id!: conducteur,
        };
        _chargement = false;
      });
    } catch (erreur) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Impossible de charger les véhicules.';
        _chargement = false;
      });
    }
  }

  Future<void> _ajouter() async {
    final enregistre = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FormVehiculeScreen(vehiculeDao: widget.vehiculeDao),
      ),
    );
    if (enregistre == true) await _charger();
  }

  Future<void> _modifier(Vehicule vehicule) async {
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

  Future<void> _ouvrirDetail(Vehicule vehicule) async {
    if (vehicule.id == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailVehiculeScreen(
          vehiculeId: vehicule.id!,
          vehiculeDao: widget.vehiculeDao,
          conducteurDao: widget.conducteurDao,
        ),
      ),
    );
    await _charger();
  }

  Future<void> _supprimer(Vehicule vehicule) async {
    if (_actionEnCours || vehicule.id == null) return;
    final confirmation = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer le véhicule'),
        content: Text(
          'Voulez-vous vraiment supprimer « ${vehicule.immatriculation} » ? '
          'Cette action est irréversible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmation != true || !mounted) return;

    setState(() => _actionEnCours = true);
    try {
      await widget.vehiculeDao.supprimer(vehicule.id!);
      SyncService.lancerEnArrierePlan();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Véhicule ${vehicule.immatriculation} supprimé.')),
      );
      await _charger();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Suppression impossible : des bons de carburant sont liés à ce véhicule.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _actionEnCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Véhicules'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _chargement ? null : _charger,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _actionEnCours ? null : _ajouter,
        icon: const Icon(Icons.add),
        label: const Text('Ajouter'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _rechercheController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Immatriculation, véhicule, conducteur...',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Expanded(
              child: _chargement
                  ? const IndicateurChargement(message: 'Chargement des véhicules...')
                  : _erreur != null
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
                      : _vehiculesFiltres.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  _vehicules.isEmpty
                                      ? 'Aucun véhicule enregistré.'
                                      : 'Aucun véhicule ne correspond à votre recherche.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    color: Colors.black54,
                                  ),
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _charger,
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                                itemCount: _vehiculesFiltres.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final vehicule = _vehiculesFiltres[index];
                                  final conducteur = vehicule.conducteurId == null
                                      ? null
                                      : _conducteurs[vehicule.conducteurId];
                                  return _CarteVehicule(
                                    vehicule: vehicule,
                                    conducteur: conducteur,
                                    onOuvrir: () => _ouvrirDetail(vehicule),
                                    onModifier: () => _modifier(vehicule),
                                    onSupprimer: () => _supprimer(vehicule),
                                  );
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CarteVehicule extends StatelessWidget {
  const _CarteVehicule({
    required this.vehicule,
    required this.conducteur,
    required this.onOuvrir,
    required this.onModifier,
    required this.onSupprimer,
  });

  final Vehicule vehicule;
  final Conducteur? conducteur;
  final VoidCallback onOuvrir;
  final VoidCallback onModifier;
  final VoidCallback onSupprimer;

  MaterialColor _couleurEtat() {
    switch (vehicule.etat) {
      case Constantes.etatActif:
        return Colors.green;
      case Constantes.etatMaintenance:
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleur = _couleurEtat();

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOuvrir,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: couleur.withValues(alpha: 0.12),
                child: Icon(Icons.local_shipping_outlined, color: couleur),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            vehicule.immatriculation,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: couleur.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            Constantes.libelleEtatVehicule(vehicule.etat),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: couleur.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${vehicule.marqueModele} • ${Constantes.libelleTypeVehicule(vehicule.type)}',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${Constantes.libelleCarburant(vehicule.carburant)} • '
                      'Réservoir ${Formats.litres(vehicule.capaciteReservoir)} • '
                      '${Formats.nombre(vehicule.kilometrage.toInt())} km',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.black54,
                      ),
                    ),
                    if (conducteur != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.person_outline,
                            size: 16,
                            color: Colors.black54,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Conducteur : ${conducteur!.nomComplet}',
                              style: theme.textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Actions',
                onSelected: (action) {
                  if (action == 'modifier') onModifier();
                  if (action == 'supprimer') onSupprimer();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'modifier',
                    child: ListTile(
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Modifier'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'supprimer',
                    child: ListTile(
                      leading: Icon(Icons.delete_outline),
                      title: Text('Supprimer'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
