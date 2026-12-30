import 'package:material_ui/material_ui.dart';

import '../../database/conducteur_dao.dart';
import '../../database/vehicule_dao.dart';
import '../../models/conducteur.dart';
import '../../services/sync_service.dart';
import '../../models/vehicule.dart';
import '../../widgets/indicateur_chargement.dart';
import '../../widgets/message_erreur.dart';
import 'affectation_screen.dart';
import 'form_conducteur_screen.dart';

/// Liste des conducteurs avec recherche, CRUD et accès aux affectations.
class ListeConducteursScreen extends StatefulWidget {
  ListeConducteursScreen({
    super.key,
    ConducteurDao? conducteurDao,
    VehiculeDao? vehiculeDao,
  })  : conducteurDao = conducteurDao ?? ConducteurDao(),
        vehiculeDao = vehiculeDao ?? VehiculeDao();

  final ConducteurDao conducteurDao;
  final VehiculeDao vehiculeDao;

  @override
  State<ListeConducteursScreen> createState() => _ListeConducteursScreenState();
}

class _ListeConducteursScreenState extends State<ListeConducteursScreen> {
  final _rechercheController = TextEditingController();

  List<Conducteur> _conducteurs = [];
  Map<int, Vehicule> _vehiculesParConducteur = {};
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

  List<Conducteur> get _conducteursFiltres {
    final terme = _rechercheController.text.trim().toLowerCase();
    if (terme.isEmpty) return _conducteurs;
    return _conducteurs.where((conducteur) {
      final vehicule = conducteur.id == null
          ? null
          : _vehiculesParConducteur[conducteur.id];
      final immat = vehicule?.immatriculation.toLowerCase() ?? '';
      return conducteur.nom.toLowerCase().contains(terme) ||
          conducteur.prenom.toLowerCase().contains(terme) ||
          conducteur.telephone.toLowerCase().contains(terme) ||
          conducteur.email.toLowerCase().contains(terme) ||
          (conducteur.numeroPermis ?? '').toLowerCase().contains(terme) ||
          immat.contains(terme);
    }).toList();
  }

  Future<void> _charger() async {
    setState(() {
      _chargement = true;
      _erreur = null;
    });
    try {
      final resultats = await Future.wait([
        widget.conducteurDao.lister(),
        widget.vehiculeDao.lister(),
      ]);
      final conducteurs = resultats[0] as List<Conducteur>;
      final vehicules = resultats[1] as List<Vehicule>;
      if (!mounted) return;
      setState(() {
        _conducteurs = conducteurs;
        _vehiculesParConducteur = {
          for (final vehicule in vehicules)
            if (vehicule.conducteurId != null)
              vehicule.conducteurId!: vehicule,
        };
        _chargement = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Impossible de charger les conducteurs.';
        _chargement = false;
      });
    }
  }

  Future<void> _ajouter() async {
    final enregistre = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FormConducteurScreen(conducteurDao: widget.conducteurDao),
      ),
    );
    if (enregistre == true) await _charger();
  }

  Future<void> _modifier(Conducteur conducteur) async {
    final enregistre = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FormConducteurScreen(
          conducteurDao: widget.conducteurDao,
          conducteur: conducteur,
        ),
      ),
    );
    if (enregistre == true) await _charger();
  }

  Future<void> _ouvrirAffectation(Conducteur conducteur) async {
    if (conducteur.id == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AffectationScreen(
          conducteurId: conducteur.id,
          conducteurDao: widget.conducteurDao,
          vehiculeDao: widget.vehiculeDao,
        ),
      ),
    );
    await _charger();
  }

  Future<void> _supprimer(Conducteur conducteur) async {
    if (_actionEnCours || conducteur.id == null) return;
    final confirmation = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer le conducteur'),
        content: Text(
          'Voulez-vous vraiment supprimer « ${conducteur.nomComplet} » ? '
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
      await widget.conducteurDao.supprimer(conducteur.id!);
      SyncService.lancerEnArrierePlan();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${conducteur.nomComplet} supprimé.')),
      );
      await _charger();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Suppression impossible : des bons ou affectations sont liés à ce conducteur.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _actionEnCours = false);
    }
  }

  String _initiales(Conducteur conducteur) {
    final p = conducteur.prenom.trim().isEmpty ? '' : conducteur.prenom.trim()[0];
    final n = conducteur.nom.trim().isEmpty ? '' : conducteur.nom.trim()[0];
    final resultat = '$p$n'.toUpperCase();
    return resultat.isEmpty ? '?' : resultat;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Conducteurs'),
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
                  hintText: 'Nom, téléphone, permis, véhicule...',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Expanded(
              child: _chargement
                  ? const IndicateurChargement(message: 'Chargement des conducteurs...')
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
                      : _conducteursFiltres.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  _conducteurs.isEmpty
                                      ? 'Aucun conducteur enregistré.'
                                      : 'Aucun conducteur ne correspond à votre recherche.',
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
                                itemCount: _conducteursFiltres.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final conducteur = _conducteursFiltres[index];
                                  final vehicule = conducteur.id == null
                                      ? null
                                      : _vehiculesParConducteur[conducteur.id];
                                  return Card(
                                    child: ListTile(
                                      onTap: () => _modifier(conducteur),
                                      leading: CircleAvatar(
                                        backgroundColor:
                                            scheme.primary.withValues(alpha: 0.12),
                                        child: Text(
                                          _initiales(conducteur),
                                          style: TextStyle(
                                            color: scheme.primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      title: Text(
                                        conducteur.nomComplet,
                                        style: theme.textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      subtitle: Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            if (conducteur.telephone.isNotEmpty)
                                              Text(conducteur.telephone),
                                            if (conducteur.email.isNotEmpty)
                                              Text(
                                                conducteur.email,
                                                style: theme.textTheme.bodySmall?.copyWith(
                                                  color: Colors.black54,
                                                ),
                                              ),
                                            if ((conducteur.numeroPermis ?? '')
                                                .trim()
                                                .isNotEmpty)
                                              Text(
                                                'Permis : ${conducteur.numeroPermis}',
                                                style: theme.textTheme.bodySmall,
                                              ),
                                            const SizedBox(height: 6),
                                            if (vehicule != null)
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: scheme.primaryContainer,
                                                  borderRadius: BorderRadius.circular(20),
                                                ),
                                                child: Text(
                                                  'Véhicule : ${vehicule.immatriculation}',
                                                  style: theme.textTheme.labelSmall?.copyWith(
                                                    color: scheme.onPrimaryContainer,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              )
                                            else
                                              Text(
                                                'Aucun véhicule affecté',
                                                style: theme.textTheme.labelSmall?.copyWith(
                                                  color: Colors.black45,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      trailing: PopupMenuButton<String>(
                                        tooltip: 'Actions',
                                        onSelected: (action) {
                                          if (action == 'modifier') _modifier(conducteur);
                                          if (action == 'affecter') {
                                            _ouvrirAffectation(conducteur);
                                          }
                                          if (action == 'supprimer') {
                                            _supprimer(conducteur);
                                          }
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
                                            value: 'affecter',
                                            child: ListTile(
                                              leading: Icon(Icons.swap_horiz),
                                              title: Text('Affectation / historique'),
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
                                    ),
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
