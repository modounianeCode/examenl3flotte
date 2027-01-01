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
import '../../services/sync_service.dart';
import '../../utils/constantes.dart';
import '../../utils/formats.dart';
import '../../utils/liens.dart';
import '../../widgets/badge_statut.dart';
import '../../widgets/indicateur_chargement.dart';
import '../../widgets/message_erreur.dart';
import 'verification_screen.dart';

/// Détail complet d'un bon de carburant : informations, photo, statut,
/// modification, suppression et validation par le gestionnaire.
class DetailBonScreen extends StatefulWidget {
  DetailBonScreen({
    super.key,
    required this.bonId,
    required this.utilisateur,
    BonDao? bonDao,
    VehiculeDao? vehiculeDao,
    ConducteurDao? conducteurDao,
    StationDao? stationDao,
  }) : bonDao = bonDao ?? BonDao(),
       vehiculeDao = vehiculeDao ?? VehiculeDao(),
       conducteurDao = conducteurDao ?? ConducteurDao(),
       stationDao = stationDao ?? StationDao();

  final int bonId;
  final Utilisateur utilisateur;
  final BonDao bonDao;
  final VehiculeDao vehiculeDao;
  final ConducteurDao conducteurDao;
  final StationDao stationDao;

  @override
  State<DetailBonScreen> createState() => _DetailBonScreenState();
}

class _DetailBonScreenState extends State<DetailBonScreen> {
  BonCarburant? _bon;
  Vehicule? _vehicule;
  Conducteur? _conducteur;
  Station? _station;
  bool _chargement = true;
  bool _actionEnCours = false;
  String? _erreur;

  bool get _estGestionnaire =>
      widget.utilisateur.role == Constantes.roleGestionnaire;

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
      final bon = await widget.bonDao.trouverParId(widget.bonId);
      if (bon == null) {
        if (!mounted) return;
        setState(() {
          _erreur = 'Bon introuvable.';
          _chargement = false;
        });
        return;
      }

      final resultats = await Future.wait([
        widget.vehiculeDao.trouverParId(bon.vehiculeId),
        widget.conducteurDao.trouverParId(bon.conducteurId),
        widget.stationDao.trouverParId(bon.stationId),
      ]);

      if (!mounted) return;
      setState(() {
        _bon = bon;
        _vehicule = resultats[0] as Vehicule?;
        _conducteur = resultats[1] as Conducteur?;
        _station = resultats[2] as Station?;
        _chargement = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Impossible de charger le bon.';
        _chargement = false;
      });
    }
  }

  bool _peutModifier(BonCarburant bon) {
    if (_estGestionnaire) return true;
    return bon.statut == Constantes.statutCree ||
        bon.statut == Constantes.statutEnAttente;
  }

  Future<void> _modifier() async {
    final bon = _bon;
    if (bon == null) return;
    final modifie = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VerificationScreen(
          bon: bon,
          utilisateur: widget.utilisateur,
          bonDao: widget.bonDao,
          vehiculeDao: widget.vehiculeDao,
          conducteurDao: widget.conducteurDao,
          stationDao: widget.stationDao,
        ),
      ),
    );
    if (modifie == true) await _charger();
  }

  Future<void> _supprimer() async {
    final bon = _bon;
    if (bon == null || bon.id == null || _actionEnCours) return;
    final confirmation = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer le bon'),
        content: Text(
          'Voulez-vous vraiment supprimer le bon ${bon.numeroBon} ? '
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
      await widget.bonDao.supprimer(bon.id!);
      SyncService.lancerEnArrierePlan();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Suppression impossible. Réessayez.';
        _actionEnCours = false;
      });
    }
  }

  Future<void> _changerStatut(String statut) async {
    final bon = _bon;
    if (bon == null || bon.id == null || _actionEnCours) return;

    final action = statut == Constantes.statutValide ? 'valider' : 'rejeter';
    final confirmation = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          statut == Constantes.statutValide
              ? 'Valider le bon'
              : 'Rejeter le bon',
        ),
        content: Text('Voulez-vous $action le bon ${bon.numeroBon} ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              statut == Constantes.statutValide ? 'Valider' : 'Rejeter',
            ),
          ),
        ],
      ),
    );
    if (confirmation != true || !mounted) return;

    setState(() => _actionEnCours = true);
    try {
      await widget.bonDao.mettreAJourStatut(bon.id!, statut);
      await widget.bonDao.mettreAJourStatutSync(
        bon.id!,
        Constantes.syncEnAttente,
      );
      SyncService.lancerEnArrierePlan();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            statut == Constantes.statutValide ? 'Bon validé.' : 'Bon rejeté.',
          ),
        ),
      );
      await _charger();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Mise à jour du statut impossible.';
        _actionEnCours = false;
      });
    } finally {
      if (mounted) setState(() => _actionEnCours = false);
    }
  }

  Future<void> _ouvrirPhoto(String chemin) async {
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

  Color _couleurSync(String statutSync) {
    switch (statutSync) {
      case Constantes.syncSynchronise:
        return Colors.green;
      case Constantes.syncEchec:
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  IconData _iconeSync(String statutSync) {
    switch (statutSync) {
      case Constantes.syncSynchronise:
        return Icons.cloud_done_outlined;
      case Constantes.syncEchec:
        return Icons.cloud_off_outlined;
      default:
        return Icons.cloud_upload_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bon = _bon;

    return Scaffold(
      appBar: AppBar(
        title: Text(bon == null ? 'Détail du bon' : 'Bon ${bon.numeroBon}'),
        actions: [
          if (bon != null && _peutModifier(bon))
            IconButton(
              tooltip: 'Modifier',
              onPressed: _actionEnCours ? null : _modifier,
              icon: const Icon(Icons.edit_outlined),
            ),
          if (bon != null && _peutModifier(bon))
            IconButton(
              tooltip: 'Supprimer',
              onPressed: _actionEnCours ? null : _supprimer,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: SafeArea(
        child: _chargement
            ? const IndicateurChargement(message: 'Chargement du bon...')
            : bon == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MessageErreur(message: _erreur ?? 'Bon introuvable.'),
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
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    bon.numeroBon,
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                BadgeStatut(statut: bon.statut),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              Formats.dateHeure(bon.dateHeure),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Icon(
                                  _iconeSync(bon.statutSync),
                                  size: 18,
                                  color: _couleurSync(bon.statutSync),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    Constantes.libelleSync(bon.statutSync),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: _couleurSync(bon.statutSync),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_estGestionnaire) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed:
                                  _actionEnCours ||
                                      bon.statut == Constantes.statutValide
                                  ? null
                                  : () =>
                                        _changerStatut(Constantes.statutValide),
                              icon: const Icon(Icons.check_circle_outline),
                              label: const Text('Valider'),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.green.shade700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed:
                                  _actionEnCours ||
                                      bon.statut == Constantes.statutRejete
                                  ? null
                                  : () =>
                                        _changerStatut(Constantes.statutRejete),
                              icon: const Icon(Icons.cancel_outlined),
                              label: const Text('Rejeter'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red.shade700,
                                minimumSize: const Size.fromHeight(52),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (bon.cheminImage != null && bon.cheminImage!.isNotEmpty)
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _ouvrirPhoto(bon.cheminImage!),
                          child: Column(
                            children: [
                              Container(
                                color: Colors.black,
                                height: 240,
                                width: double.infinity,
                                child: File(bon.cheminImage!).existsSync()
                                    ? Image.file(
                                        File(bon.cheminImage!),
                                        fit: BoxFit.contain,
                                      )
                                    : const Center(
                                        child: Text(
                                          'Photo du ticket introuvable',
                                          style: TextStyle(
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(10),
                                child: Row(
                                  children: [
                                    const Icon(Icons.zoom_in, size: 18),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Photo du ticket — toucher pour agrandir',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.hide_image_outlined),
                          title: const Text('Aucune photo jointe'),
                          subtitle: const Text(
                            'Ce bon a été saisi manuellement sans photo.',
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Informations du plein',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _LigneDetail(
                              icone: Icons.local_gas_station_outlined,
                              libelle: 'Station',
                              valeur: _station == null
                                  ? 'Station #${bon.stationId}'
                                  : '${_station!.nom} (${_station!.ville})',
                            ),
                            _LigneDetail(
                              icone: Icons.local_shipping_outlined,
                              libelle: 'Véhicule',
                              valeur: _vehicule == null
                                  ? 'Véhicule #${bon.vehiculeId}'
                                  : '${_vehicule!.immatriculation} — '
                                        '${_vehicule!.marqueModele}',
                            ),
                            _LigneDetail(
                              icone: Icons.person_outline,
                              libelle: 'Conducteur',
                              valeur:
                                  _conducteur?.nomComplet ??
                                  'Conducteur #${bon.conducteurId}',
                            ),
                            _LigneDetail(
                              icone: Icons.local_gas_station,
                              libelle: 'Carburant',
                              valeur: Constantes.libelleCarburant(
                                bon.typeCarburant,
                              ),
                            ),
                            _LigneDetail(
                              icone: Icons.opacity_outlined,
                              libelle: 'Litres',
                              valeur: Formats.litres(bon.litres),
                            ),
                            _LigneDetail(
                              icone: Icons.sell_outlined,
                              libelle: 'Prix unitaire',
                              valeur: '${Formats.fcfa(bon.prixUnitaire)}/L',
                            ),
                            _LigneDetail(
                              icone: Icons.payments_outlined,
                              libelle: 'Montant total',
                              valeur: Formats.fcfa(bon.montant),
                              important: true,
                            ),
                            _LigneDetail(
                              icone: Icons.speed_outlined,
                              libelle: 'Kilométrage',
                              valeur:
                                  '${Formats.nombre(bon.kilometrage.toInt())} km',
                            ),
                            _LigneDetail(
                              icone: Icons.schedule,
                              libelle: 'Date et heure',
                              valeur: Formats.dateHeure(bon.dateHeure),
                            ),
                            const Divider(height: 24),
                            Row(
                              children: [
                                Text(
                                  'Statut : ',
                                  style: theme.textTheme.bodyMedium,
                                ),
                                BadgeStatut(statut: bon.statut, compact: true),
                              ],
                            ),
                            if (_station != null &&
                                _station!.adresse.trim().isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Adresse station : ${_station!.adresse}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                            if (_station != null &&
                                (_station!.contact.trim().isNotEmpty ||
                                    _station!.adresse.trim().isNotEmpty)) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (_station!.contact.trim().isNotEmpty)
                                    ActionChip(
                                      avatar: const Icon(
                                        Icons.phone_outlined,
                                        size: 17,
                                      ),
                                      label: const Text('Appeler la station'),
                                      onPressed: () => Liens.appeler(
                                        context,
                                        _station!.contact,
                                      ),
                                    ),
                                  if (_station!.adresse.trim().isNotEmpty)
                                    ActionChip(
                                      avatar: const Icon(
                                        Icons.directions_outlined,
                                        size: 17,
                                      ),
                                      label: const Text('Itinéraire'),
                                      onPressed: () => Liens.ouvrirCarte(
                                        context,
                                        '${_station!.nom}, ${_station!.adresse}, '
                                        '${_station!.ville}',
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            if (_conducteur != null &&
                                (_conducteur!.telephone.trim().isNotEmpty ||
                                    _conducteur!.email.trim().isNotEmpty)) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (_conducteur!.telephone.trim().isNotEmpty)
                                    ActionChip(
                                      avatar: const Icon(
                                        Icons.phone_outlined,
                                        size: 17,
                                      ),
                                      label: const Text(
                                        'Appeler le conducteur',
                                      ),
                                      onPressed: () => Liens.appeler(
                                        context,
                                        _conducteur!.telephone,
                                      ),
                                    ),
                                  if (_conducteur!.email.trim().isNotEmpty)
                                    ActionChip(
                                      avatar: const Icon(
                                        Icons.mail_outline,
                                        size: 17,
                                      ),
                                      label: const Text('E-mail conducteur'),
                                      onPressed: () => Liens.envoyerEmail(
                                        context,
                                        _conducteur!.email,
                                        sujet:
                                            'Bon de carburant ${bon.numeroBon}',
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 0.5,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _iconeSync(bon.statutSync),
                            size: 18,
                            color: _couleurSync(bon.statutSync),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Synchronisation : '
                              '${Constantes.libelleSync(bon.statutSync)}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _LigneDetail extends StatelessWidget {
  const _LigneDetail({
    required this.icone,
    required this.libelle,
    required this.valeur,
    this.important = false,
  });

  final IconData icone;
  final String libelle;
  final String valeur;
  final bool important;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(child: Text(libelle, style: theme.textTheme.bodyMedium)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              valeur,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: important ? FontWeight.bold : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
