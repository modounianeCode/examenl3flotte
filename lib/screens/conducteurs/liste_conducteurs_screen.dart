import 'package:material_ui/material_ui.dart';

import '../../database/conducteur_dao.dart';
import '../../database/vehicule_dao.dart';
import '../../models/conducteur.dart';
import '../../services/sync_service.dart';
import '../../models/vehicule.dart';
import '../../utils/liens.dart';
import '../../widgets/etat_vide.dart';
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
  }) : conducteurDao = conducteurDao ?? ConducteurDao(),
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
            if (vehicule.conducteurId != null) vehicule.conducteurId!: vehicule,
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
        builder: (_) =>
            FormConducteurScreen(conducteurDao: widget.conducteurDao),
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
    final p = conducteur.prenom.trim().isEmpty
        ? ''
        : conducteur.prenom.trim()[0];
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
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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
                  ? const IndicateurChargement(
                      message: 'Chargement des conducteurs...',
                    )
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
                  ? EtatVide(
                      icone: Icons.people_outline,
                      titre: _conducteurs.isEmpty
                          ? 'Aucun conducteur enregistré'
                          : 'Aucun résultat',
                      message: _conducteurs.isEmpty
                          ? 'Ajoutez un conducteur pour lui affecter un véhicule et suivre ses pleins.'
                          : 'Aucun conducteur ne correspond à votre recherche.',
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
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => _modifier(conducteur),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  14,
                                  6,
                                  14,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 23,
                                      backgroundColor: scheme.primaryContainer
                                          .withValues(alpha: 0.8),
                                      child: Text(
                                        _initiales(conducteur),
                                        style: TextStyle(
                                          color: scheme.primary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            conducteur.nomComplet,
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                ),
                                          ),
                                          const SizedBox(height: 4),
                                          if (conducteur.telephone.isNotEmpty)
                                            _LigneContact(
                                              icone: Icons.phone_outlined,
                                              texte: conducteur.telephone,
                                              onTap: () => Liens.appeler(
                                                context,
                                                conducteur.telephone,
                                              ),
                                            ),
                                          if (conducteur.email.isNotEmpty)
                                            _LigneContact(
                                              icone: Icons.mail_outline,
                                              texte: conducteur.email,
                                              onTap: () => Liens.envoyerEmail(
                                                context,
                                                conducteur.email,
                                              ),
                                            ),
                                          if ((conducteur.numeroPermis ?? '')
                                              .trim()
                                              .isNotEmpty)
                                            Text(
                                              'Permis : ${conducteur.numeroPermis}',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                  ),
                                            ),
                                          const SizedBox(height: 8),
                                          if (vehicule != null)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 9,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: scheme.primaryContainer,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .local_shipping_outlined,
                                                    size: 14,
                                                    color: scheme
                                                        .onPrimaryContainer,
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    vehicule.immatriculation,
                                                    style: theme
                                                        .textTheme
                                                        .labelSmall
                                                        ?.copyWith(
                                                          color: scheme
                                                              .onPrimaryContainer,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            )
                                          else
                                            Row(
                                              children: [
                                                Icon(
                                                  Icons.link_off_outlined,
                                                  size: 14,
                                                  color:
                                                      scheme.onSurfaceVariant,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  'Aucun véhicule affecté',
                                                  style: theme
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        color: scheme
                                                            .onSurfaceVariant,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                ),
                                              ],
                                            ),
                                        ],
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      tooltip: 'Actions',
                                      icon: const Icon(Icons.more_vert_rounded),
                                      onSelected: (action) {
                                        if (action == 'modifier') {
                                          _modifier(conducteur);
                                        }
                                        if (action == 'appeler') {
                                          Liens.appeler(
                                            context,
                                            conducteur.telephone,
                                          );
                                        }
                                        if (action == 'email') {
                                          Liens.envoyerEmail(
                                            context,
                                            conducteur.email,
                                            sujet:
                                                'Flotte & Carburant — '
                                                '${conducteur.nomComplet}',
                                          );
                                        }
                                        if (action == 'affecter') {
                                          _ouvrirAffectation(conducteur);
                                        }
                                        if (action == 'supprimer') {
                                          _supprimer(conducteur);
                                        }
                                      },
                                      itemBuilder: (context) => [
                                        const PopupMenuItem(
                                          value: 'modifier',
                                          child: ListTile(
                                            leading: Icon(Icons.edit_outlined),
                                            title: Text('Modifier'),
                                            contentPadding: EdgeInsets.zero,
                                          ),
                                        ),
                                        if (conducteur.telephone.isNotEmpty)
                                          const PopupMenuItem(
                                            value: 'appeler',
                                            child: ListTile(
                                              leading: Icon(
                                                Icons.phone_outlined,
                                              ),
                                              title: Text('Appeler'),
                                              contentPadding: EdgeInsets.zero,
                                            ),
                                          ),
                                        if (conducteur.email.isNotEmpty)
                                          const PopupMenuItem(
                                            value: 'email',
                                            child: ListTile(
                                              leading: Icon(Icons.mail_outline),
                                              title: Text('Envoyer un e-mail'),
                                              contentPadding: EdgeInsets.zero,
                                            ),
                                          ),
                                        const PopupMenuItem(
                                          value: 'affecter',
                                          child: ListTile(
                                            leading: Icon(Icons.swap_horiz),
                                            title: Text(
                                              'Affectation / historique',
                                            ),
                                            contentPadding: EdgeInsets.zero,
                                          ),
                                        ),
                                        const PopupMenuItem(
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

/// Ligne de coordonnées cliquable (appel téléphonique ou e-mail).
class _LigneContact extends StatelessWidget {
  const _LigneContact({
    required this.icone,
    required this.texte,
    required this.onTap,
  });

  final IconData icone;
  final String texte;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Icon(icone, size: 14, color: scheme.primary),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                texte,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
