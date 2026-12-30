import 'package:material_ui/material_ui.dart';

import '../../models/utilisateur.dart';
import '../../services/auth_service.dart';
import '../../services/sync_service.dart';
import '../../utils/constantes.dart';
import '../../utils/theme.dart';
import '../../widgets/message_erreur.dart';
import '../../widgets/section_titre.dart';
import '../bons/liste_bons_screen.dart';
import '../bons/scan_screen.dart';
import '../conducteurs/liste_conducteurs_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../stations/liste_stations_screen.dart';
import '../vehicules/liste_vehicules_screen.dart';

/// Écran d'accueil : point de départ vers les modules métier.
/// Le gestionnaire accède à toute la flotte, le conducteur à ses bons.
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

  Future<void> _ouvrir(Widget ecran) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ecran));
  }

  Future<void> _scanner() async {
    final enregistre = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ScanScreen(utilisateur: widget.utilisateur),
      ),
    );
    if (enregistre == true && mounted) {
      await _ouvrir(ListeBonsScreen(utilisateur: widget.utilisateur));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final utilisateur = widget.utilisateur;
    final estGestionnaire = utilisateur.role == Constantes.roleGestionnaire;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            _EnteteAccueil(
              utilisateur: utilisateur,
              initiales: _initiales(utilisateur.prenom, utilisateur.nom),
              estGestionnaire: estGestionnaire,
              syncEnCours: _syncEnCours,
              syncErreur: _syncErreur,
              syncMessage: _syncMessage,
              deconnexionEnCours: _deconnexionEnCours,
              onSynchroniser: () => _synchroniser(),
              onDeconnecter: _seDeconnecter,
            ),
            if (_erreur != null) ...[
              const SizedBox(height: 14),
              MessageErreur(message: _erreur),
            ],
            const SizedBox(height: 16),
            _BoutonScanner(onTap: _scanner),
            const SizedBox(height: 14),
            if (estGestionnaire)
              _AccesTableauBord(onTap: () => _ouvrir(DashboardScreen())),
            const SizedBox(height: 14),
            SectionTitre(titre: 'Accès rapide', icone: Icons.grid_view_rounded),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, contraintes) {
                final largeur = estGestionnaire
                    ? (contraintes.maxWidth - 12) / 2
                    : contraintes.maxWidth;
                final tuiles = <Widget>[
                  if (estGestionnaire)
                    _TuileAcces(
                      largeur: largeur,
                      icone: Icons.receipt_long_outlined,
                      titre: 'Bons de carburant',
                      sousTitre: 'Consulter, filtrer et valider',
                      onTap: () =>
                          _ouvrir(ListeBonsScreen(utilisateur: utilisateur)),
                    )
                  else
                    _TuileAcces(
                      largeur: largeur,
                      icone: Icons.receipt_long_outlined,
                      titre: 'Mes bons',
                      sousTitre: 'Suivre mes pleins',
                      onTap: () =>
                          _ouvrir(ListeBonsScreen(utilisateur: utilisateur)),
                    ),
                  if (estGestionnaire)
                    _TuileAcces(
                      largeur: largeur,
                      icone: Icons.local_shipping_outlined,
                      titre: 'Véhicules',
                      sousTitre: 'Flotte et historique',
                      onTap: () => _ouvrir(ListeVehiculesScreen()),
                    ),
                  if (estGestionnaire)
                    _TuileAcces(
                      largeur: largeur,
                      icone: Icons.people_outline,
                      titre: 'Conducteurs',
                      sousTitre: 'Fiches et affectations',
                      onTap: () => _ouvrir(ListeConducteursScreen()),
                    ),
                  if (estGestionnaire)
                    _TuileAcces(
                      largeur: largeur,
                      icone: Icons.local_gas_station_outlined,
                      titre: 'Stations-service',
                      sousTitre: 'Réseau et contacts',
                      onTap: () => _ouvrir(ListeStationsScreen()),
                    ),
                ];
                return Wrap(spacing: 12, runSpacing: 12, children: tuiles);
              },
            ),
            const SizedBox(height: 24),
            Text(
              'Les données sont enregistrées sur l\'appareil puis synchronisées '
              'avec Firebase dès que le réseau est disponible.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnteteAccueil extends StatelessWidget {
  const _EnteteAccueil({
    required this.utilisateur,
    required this.initiales,
    required this.estGestionnaire,
    required this.syncEnCours,
    required this.syncErreur,
    required this.syncMessage,
    required this.deconnexionEnCours,
    required this.onSynchroniser,
    required this.onDeconnecter,
  });

  final Utilisateur utilisateur;
  final String initiales;
  final bool estGestionnaire;
  final bool syncEnCours;
  final bool syncErreur;
  final String? syncMessage;
  final bool deconnexionEnCours;
  final VoidCallback onSynchroniser;
  final VoidCallback onDeconnecter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nom = utilisateur.nomComplet.isEmpty
        ? 'Utilisateur'
        : utilisateur.nomComplet;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF123A34),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF123A34).withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.accentCarburant,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  initiales,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.encre,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bonjour,',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white70,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      nom,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      utilisateur.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            estGestionnaire
                                ? Icons.admin_panel_settings_outlined
                                : Icons.drive_eta_outlined,
                            size: 15,
                            color: AppTheme.accentCarburant,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            Constantes.libelleRole(utilisateur.role),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Se déconnecter',
                onPressed: deconnexionEnCours ? null : onDeconnecter,
                color: Colors.white,
                icon: deconnexionEnCours
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.logout_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                if (syncEnCours)
                  const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                else
                  Icon(
                    syncErreur
                        ? Icons.cloud_off_outlined
                        : Icons.cloud_done_outlined,
                    size: 17,
                    color: syncErreur
                        ? const Color(0xFFFFB4A8)
                        : const Color(0xFF9DE3B8),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    syncEnCours
                        ? 'Synchronisation en cours...'
                        : (syncMessage ?? 'Synchronisation active'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: syncErreur
                          ? const Color(0xFFFFC7BD)
                          : Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Synchroniser maintenant',
                  onPressed: syncEnCours ? null : onSynchroniser,
                  color: Colors.white,
                  disabledColor: Colors.white38,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.sync_rounded, size: 19),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BoutonScanner extends StatelessWidget {
  const _BoutonScanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: AppTheme.accentCarburant,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: AppTheme.encre.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.document_scanner_outlined,
                  color: AppTheme.encre,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Scanner un ticket',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppTheme.encre,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Photo ou galerie, lecture OCR et enregistrement du plein',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.encre.withValues(alpha: 0.75),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_rounded, color: AppTheme.encre),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccesTableauBord extends StatelessWidget {
  const _AccesTableauBord({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.dashboard_outlined,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tableau de bord',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Pleins, dépenses, consommation et état de la flotte',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _TuileAcces extends StatelessWidget {
  const _TuileAcces({
    required this.largeur,
    required this.icone,
    required this.titre,
    required this.sousTitre,
    required this.onTap,
  });

  final double largeur;
  final IconData icone;
  final String titre;
  final String sousTitre;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: largeur,
      height: 160,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer.withValues(
                      alpha: 0.75,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icone,
                    size: 21,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  titre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sousTitre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
