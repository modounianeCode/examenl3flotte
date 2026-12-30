import 'package:material_ui/material_ui.dart';

import '../../models/utilisateur.dart';
import '../../services/auth_service.dart';
import '../../services/sync_service.dart';
import '../../utils/constantes.dart';
import '../../widgets/message_erreur.dart';
import '../bons/liste_bons_screen.dart';
import '../bons/scan_screen.dart';
import '../conducteurs/liste_conducteurs_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../stations/liste_stations_screen.dart';
import '../vehicules/liste_vehicules_screen.dart';

/// Écran d'accueil provisoire après connexion.
/// Les modules métier (stations, véhicules, conducteurs, bons, tableau de bord)
/// viendront s'y greffer aux étapes suivantes.
class AccueilScreen extends StatefulWidget {
  const AccueilScreen({
    super.key,
    required this.utilisateur,
    required this.authService,
  });

  final Utilisateur utilisateur;
  final AuthService authService;

  @override
  State<AccueilScreen> createState() => _AccueilScreenState();
}

class _AccueilScreenState extends State<AccueilScreen> {
  bool _deconnexionEnCours = false;
  bool _syncEnCours = false;
  String? _syncMessage;
  bool _syncErreur = false;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    SyncService.instance.demarrerEcouteReseau();
    _synchroniser(silencieux: true);
  }

  @override
  void dispose() {
    SyncService.instance.arreterEcouteReseau();
    super.dispose();
  }

  Future<void> _synchroniser({bool silencieux = false}) async {
    if (_syncEnCours) return;
    setState(() {
      _syncEnCours = true;
      if (!silencieux) {
        _syncMessage = null;
        _syncErreur = false;
      }
    });
    try {
      final resultat = await SyncService.instance.synchroniser(
        utilisateur: widget.utilisateur,
      );
      if (!mounted) return;
      setState(() {
        _syncEnCours = false;
        _syncMessage = resultat.resume;
        _syncErreur = !resultat.estSucces && !resultat.estHorsLigne;
      });
      if (!silencieux) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(resultat.resume)));
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _syncEnCours = false;
        _syncMessage = 'Synchronisation impossible. Réessayez plus tard.';
        _syncErreur = true;
      });
    }
  }

  Future<void> _seDeconnecter() async {
    if (_deconnexionEnCours) return;
    setState(() {
      _deconnexionEnCours = true;
      _erreur = null;
    });
    try {
      await widget.authService.deconnecter();
      // AuthGate bascule automatiquement vers l'écran de connexion.
    } catch (erreur) {
      if (!mounted) return;
      setState(() {
        _erreur =
            'Déconnexion impossible : ${AuthService.traduireErreur(erreur)}';
        _deconnexionEnCours = false;
      });
    }
  }

  String _initiales(String prenom, String nom) {
    final p = prenom.trim().isEmpty ? '' : prenom.trim()[0];
    final n = nom.trim().isEmpty ? '' : nom.trim()[0];
    final resultat = '$p$n'.toUpperCase();
    return resultat.isEmpty ? '?' : resultat;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final utilisateur = widget.utilisateur;
    final estGestionnaire = utilisateur.role == Constantes.roleGestionnaire;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Accueil'),
        actions: [
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: _deconnexionEnCours ? null : _seDeconnecter,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_erreur != null) ...[
              MessageErreur(message: _erreur),
              const SizedBox(height: 16),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: scheme.primaryContainer,
                      child: Text(
                        _initiales(utilisateur.prenom, utilisateur.nom),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            utilisateur.nomComplet.isEmpty
                                ? 'Utilisateur'
                                : utilisateur.nomComplet,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            utilisateur.email,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Chip(
                            avatar: Icon(
                              estGestionnaire
                                  ? Icons.admin_panel_settings_outlined
                                  : Icons.drive_eta_outlined,
                              size: 18,
                            ),
                            label: Text(
                              Constantes.libelleRole(utilisateur.role),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: _syncEnCours
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Icon(
                        _syncErreur
                            ? Icons.cloud_off_outlined
                            : Icons.cloud_sync_outlined,
                        color: _syncErreur ? scheme.error : scheme.primary,
                      ),
                title: const Text('Synchronisation'),
                subtitle: Text(
                  _syncMessage ?? 'Envoi des données locales vers Firebase et récupération des données distantes.',
                  style: TextStyle(
                    color: _syncErreur ? scheme.error : Colors.black54,
                  ),
                ),
                trailing: IconButton(
                  tooltip: 'Synchroniser maintenant',
                  onPressed: _syncEnCours ? null : _synchroniser,
                  icon: const Icon(Icons.sync),
                ),
              ),
            ),
            if (estGestionnaire) ...[
              const SizedBox(height: 16),
              Card(
                color: scheme.secondaryContainer,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  leading: Icon(
                    Icons.dashboard_outlined,
                    color: scheme.onSecondaryContainer,
                  ),
                  title: Text(
                    'Tableau de bord',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    'Véhicules, conducteurs, pleins, dépenses et consommation',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSecondaryContainer.withValues(alpha: 0.8),
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: scheme.onSecondaryContainer,
                  ),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => DashboardScreen()),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 16),
            Card(
              color: scheme.primary,
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                leading: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: scheme.onPrimary.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.document_scanner_outlined,
                    color: scheme.onPrimary,
                  ),
                ),
                title: Text(
                  'Scanner un ticket',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  'Caméra ou galerie, OCR et enregistrement du plein',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onPrimary.withValues(alpha: 0.85),
                  ),
                ),
                trailing: Icon(Icons.chevron_right, color: scheme.onPrimary),
                onTap: () async {
                  final enregistre = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => ScanScreen(utilisateur: utilisateur),
                    ),
                  );
                  if (enregistre == true && context.mounted) {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            ListeBonsScreen(utilisateur: utilisateur),
                      ),
                    );
                  }
                },
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: Icon(
                  Icons.receipt_long_outlined,
                  color: scheme.primary,
                ),
                title: Text(estGestionnaire ? 'Bons de carburant' : 'Mes bons'),
                subtitle: Text(
                  estGestionnaire
                      ? 'Liste, recherche, filtres, détail et validation'
                      : 'Consulter mes pleins et leur statut',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ListeBonsScreen(utilisateur: utilisateur),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info_outline, color: scheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          estGestionnaire
                              ? 'Espace Gestionnaire'
                              : 'Espace Conducteur',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      estGestionnaire
                          ? 'Vous pourrez gérer toute la flotte : stations, '
                                'véhicules, conducteurs, validation des bons et '
                                'tableau de bord.'
                          : 'Vous pourrez enregistrer vos pleins de carburant '
                                'et consulter uniquement vos propres bons.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Les modules métier seront ajoutés progressivement.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (estGestionnaire) ...[
              const SizedBox(height: 16),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        Icons.local_shipping_outlined,
                        color: scheme.primary,
                      ),
                      title: const Text('Véhicules'),
                      subtitle: const Text(
                        'Flotte, recherche, détail et historique des pleins',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ListeVehiculesScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.people_outline,
                        color: scheme.primary,
                      ),
                      title: const Text('Conducteurs'),
                      subtitle: const Text(
                        'Fiches, affectations aux véhicules et historique',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ListeConducteursScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.local_gas_station_outlined,
                        color: scheme.primary,
                      ),
                      title: const Text('Stations-service'),
                      subtitle: const Text(
                        'Consulter, ajouter, modifier ou désactiver',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ListeStationsScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _deconnexionEnCours ? null : _seDeconnecter,
              icon: _deconnexionEnCours
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.logout),
              label: Text(
                _deconnexionEnCours ? 'Déconnexion...' : 'Se déconnecter',
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
