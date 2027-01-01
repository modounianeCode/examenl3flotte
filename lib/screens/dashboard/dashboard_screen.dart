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
import '../../utils/liens.dart';
import '../../utils/theme.dart';
import '../../widgets/badge_statut.dart';
import '../../widgets/indicateur_chargement.dart';
import '../../widgets/message_erreur.dart';
import '../../widgets/section_titre.dart';

/// Tableau de bord du gestionnaire :
/// véhicules (dont actifs), conducteurs, pleins par statut, litres,
/// dépenses du mois, consommation moyenne par véhicule (L/100 km) et
/// état de synchronisation.
class DashboardScreen extends StatefulWidget {
  DashboardScreen({
    super.key,
    VehiculeDao? vehiculeDao,
    ConducteurDao? conducteurDao,
    StationDao? stationDao,
    BonDao? bonDao,
  }) : vehiculeDao = vehiculeDao ?? VehiculeDao(),
       conducteurDao = conducteurDao ?? ConducteurDao(),
       stationDao = stationDao ?? StationDao(),
       bonDao = bonDao ?? BonDao();

  final VehiculeDao vehiculeDao;
  final ConducteurDao conducteurDao;
  final StationDao stationDao;
  final BonDao bonDao;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<Vehicule> _vehicules = [];
  List<Conducteur> _conducteurs = [];
  List<Station> _stations = [];
  List<BonCarburant> _bons = [];
  Map<String, int> _pleinsParStatut = {
    for (final statut in Constantes.statuts) statut: 0,
  };
  Map<String, int> _syncParStatut = {
    Constantes.syncEnAttente: 0,
    Constantes.syncSynchronise: 0,
    Constantes.syncEchec: 0,
  };
  List<_ConsommationVehicule> _consommations = [];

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
      final resultats = await Future.wait([
        widget.vehiculeDao.lister(),
        widget.conducteurDao.lister(),
        widget.stationDao.lister(inclureInactives: true),
        widget.bonDao.lister(),
      ]);
      final vehicules = resultats[0] as List<Vehicule>;
      final conducteurs = resultats[1] as List<Conducteur>;
      final stations = resultats[2] as List<Station>;
      final bons = resultats[3] as List<BonCarburant>;

      final parStatut = <String, int>{
        for (final statut in Constantes.statuts) statut: 0,
      };
      final parSync = <String, int>{
        Constantes.syncEnAttente: 0,
        Constantes.syncSynchronise: 0,
        Constantes.syncEchec: 0,
      };
      final bonsParVehicule = <int, List<BonCarburant>>{};

      for (final bon in bons) {
        parStatut[bon.statut] = (parStatut[bon.statut] ?? 0) + 1;
        parSync[bon.statutSync] = (parSync[bon.statutSync] ?? 0) + 1;
        (bonsParVehicule[bon.vehiculeId] ??= []).add(bon);
      }

      final consommations = <_ConsommationVehicule>[];
      final vehiculesParId = {
        for (final vehicule in vehicules)
          if (vehicule.id != null) vehicule.id!: vehicule,
      };
      for (final entree in bonsParVehicule.entries) {
        final vehicule = vehiculesParId[entree.key];
        if (vehicule == null) continue;
        final liste = [...entree.value]
          ..sort((a, b) => a.kilometrage.compareTo(b.kilometrage));
        if (liste.length < 2) continue;
        final distance = liste.last.kilometrage - liste.first.kilometrage;
        if (distance <= 0) continue;
        final litres = liste.fold<double>(
          0,
          (total, bon) => total + bon.litres,
        );
        consommations.add(
          _ConsommationVehicule(
            vehicule: vehicule,
            litres: litres,
            distance: distance,
            l100: litres / distance * 100,
          ),
        );
      }
      consommations.sort((a, b) => b.l100.compareTo(a.l100));

      if (!mounted) return;
      setState(() {
        _vehicules = vehicules;
        _conducteurs = conducteurs;
        _stations = stations;
        _bons = bons;
        _pleinsParStatut = parStatut;
        _syncParStatut = parSync;
        _consommations = consommations;
        _chargement = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Impossible de charger le tableau de bord.';
        _chargement = false;
      });
    }
  }

  List<BonCarburant> _bonsDuMois(DateTime maintenant) {
    return _bons.where((bon) {
      return bon.dateHeure.year == maintenant.year &&
          bon.dateHeure.month == maintenant.month;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tableau de bord'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _chargement ? null : _charger,
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: _chargement
            ? const IndicateurChargement(
                message: 'Chargement des statistiques...',
              )
            : _erreur != null && _bons.isEmpty && _vehicules.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MessageErreur(message: _erreur!),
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
                child: _construireContenu(context),
              ),
      ),
    );
  }

  Widget _construireContenu(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final maintenant = DateTime.now();
    final bonsDuMois = _bonsDuMois(maintenant);
    final vehiculesActifs = _vehicules
        .where((vehicule) => vehicule.etat == Constantes.etatActif)
        .length;
    final stationsActives = _stations.where((station) => station.actif).length;
    final totalLitres = _bons.fold<double>(
      0,
      (total, bon) => total + bon.litres,
    );
    final totalMontant = _bons.fold<double>(
      0,
      (total, bon) => total + bon.montant,
    );
    final depensesMois = bonsDuMois.fold<double>(
      0,
      (total, bon) => total + bon.montant,
    );
    final litresMois = bonsDuMois.fold<double>(
      0,
      (total, bon) => total + bon.litres,
    );
    final enAttente = _pleinsParStatut[Constantes.statutEnAttente] ?? 0;
    final aSynchroniser = _syncParStatut[Constantes.syncEnAttente] ?? 0;
    final synchronises = _syncParStatut[Constantes.syncSynchronise] ?? 0;
    final echecs = _syncParStatut[Constantes.syncEchec] ?? 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (_erreur != null) ...[
          MessageErreur(message: _erreur!),
          const SizedBox(height: 14),
        ],
        SectionTitre(
          titre: 'Situation de ${Formats.moisAnnee(maintenant)}',
          icone: Icons.calendar_month_outlined,
        ),
        const SizedBox(height: 12),
        _CarteDepenses(
          montantMois: depensesMois,
          montantTotal: totalMontant,
          litresMois: litresMois,
          litresTotal: totalLitres,
          nombrePleinsMois: bonsDuMois.length,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _CarteStatistique(
                icone: Icons.local_shipping_outlined,
                titre: 'Véhicules',
                valeur: '${_vehicules.length}',
                detail:
                    '$vehiculesActifs actif${vehiculesActifs > 1 ? 's' : ''}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _CarteStatistique(
                icone: Icons.people_outline,
                titre: 'Conducteurs',
                valeur: '${_conducteurs.length}',
                detail: 'fiches enregistrées',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _CarteStatistique(
                icone: Icons.receipt_long_outlined,
                titre: 'Pleins',
                valeur: '${_bons.length}',
                detail: enAttente == 0
                    ? 'aucun en attente'
                    : '$enAttente en attente',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _CarteStatistique(
                icone: Icons.local_gas_station_outlined,
                titre: 'Stations',
                valeur: '${_stations.length}',
                detail:
                    '$stationsActives active${stationsActives > 1 ? 's' : ''}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const SectionTitre(
          titre: 'Pleins par statut',
          icone: Icons.donut_large_outlined,
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (final statut in Constantes.statuts) ...[
                  _LigneStatut(
                    statut: statut,
                    nombre: _pleinsParStatut[statut] ?? 0,
                    total: _bons.isEmpty ? 0 : _bons.length,
                  ),
                  if (statut != Constantes.statuts.last)
                    const SizedBox(height: 16),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        SectionTitre(
          titre: 'Conducteurs (${_conducteurs.length})',
          icone: Icons.people_outline,
          sousTitre: 'Les comptes créés avec le rôle Conducteur apparaissent ici automatiquement.',
        ),
        const SizedBox(height: 10),
        if (_conducteurs.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.person_off_outlined),
              title: Text('Aucun conducteur enregistré'),
              subtitle: Text(
                'Ajoutez un conducteur ou créez un compte avec le rôle Conducteur.',
              ),
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < _conducteurs.length; i++) ...[
                  _LigneConducteur(
                    conducteur: _conducteurs[i],
                    vehicules: _vehicules,
                  ),
                  if (i < _conducteurs.length - 1)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                ],
              ],
            ),
          ),
        const SizedBox(height: 24),
        const SectionTitre(
          titre: 'Consommation moyenne',
          icone: Icons.speed_outlined,
          sousTitre: 'En litres aux 100 km, à partir des pleins enregistrés.',
        ),
        const SizedBox(height: 10),
        if (_consommations.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Consommation non calculable'),
              subtitle: Text(
                'Il faut au moins deux pleins avec des kilométrages différents '
                'pour un même véhicule.',
              ),
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < _consommations.length; i++) ...[
                  _LigneConsommation(consommation: _consommations[i]),
                  if (i < _consommations.length - 1)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                ],
              ],
            ),
          ),
        const SizedBox(height: 24),
        const SectionTitre(
          titre: 'Synchronisation',
          icone: Icons.cloud_outlined,
          sousTitre: 'Répartition des bons enregistrés sur cet appareil.',
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            child: Row(
              children: [
                Expanded(
                  child: _ElementSync(
                    icone: Icons.cloud_upload_outlined,
                    couleur: AppTheme.alerte,
                    libelle: 'À envoyer',
                    valeur: '$aSynchroniser',
                  ),
                ),
                Container(width: 1, height: 44, color: scheme.outlineVariant),
                Expanded(
                  child: _ElementSync(
                    icone: Icons.cloud_done_outlined,
                    couleur: AppTheme.succes,
                    libelle: 'Synchronisés',
                    valeur: '$synchronises',
                  ),
                ),
                Container(width: 1, height: 44, color: scheme.outlineVariant),
                Expanded(
                  child: _ElementSync(
                    icone: Icons.cloud_off_outlined,
                    couleur: AppTheme.danger,
                    libelle: 'Échecs',
                    valeur: '$echecs',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CarteDepenses extends StatelessWidget {
  const _CarteDepenses({
    required this.montantMois,
    required this.montantTotal,
    required this.litresMois,
    required this.litresTotal,
    required this.nombrePleinsMois,
  });

  final double montantMois;
  final double montantTotal;
  final double litresMois;
  final double litresTotal;
  final int nombrePleinsMois;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF123A34),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dépenses du mois',
            style: theme.textTheme.labelMedium?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              Formats.fcfa(montantMois),
              style: theme.textTheme.headlineMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${Formats.fcfa(montantTotal)} dépensés depuis le début du suivi',
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _MiniStat(
                    libelle: 'Litres ce mois',
                    valeur: Formats.litres(litresMois),
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    libelle: 'Litres au total',
                    valeur: Formats.litres(litresTotal),
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    libelle: 'Pleins ce mois',
                    valeur: '$nombrePleinsMois',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.libelle, required this.valeur});

  final String libelle;
  final String valeur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          valeur,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          libelle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white70,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _CarteStatistique extends StatelessWidget {
  const _CarteStatistique({
    required this.icone,
    required this.titre,
    required this.valeur,
    required this.detail,
  });

  final IconData icone;
  final String titre;
  final String valeur;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icone, size: 18, color: scheme.primary),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    titre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                valeur,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  fontSize: 25,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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

class _LigneStatut extends StatelessWidget {
  const _LigneStatut({
    required this.statut,
    required this.nombre,
    required this.total,
  });

  final String statut;
  final int nombre;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleur = BadgeStatut.couleurPour(statut);
    final fraction = total == 0 ? 0.0 : (nombre / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: couleur.shade600,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                Constantes.libelleStatut(statut),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '$nombre',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 7,
            backgroundColor: couleur.shade100,
            valueColor: AlwaysStoppedAnimation<Color>(couleur.shade600),
          ),
        ),
      ],
    );
  }
}

class _LigneConducteur extends StatelessWidget {
  const _LigneConducteur({required this.conducteur, required this.vehicules});

  final Conducteur conducteur;
  final List<Vehicule> vehicules;

  String _initiales() {
    final prenom = conducteur.prenom.trim();
    final nom = conducteur.nom.trim();
    final initiales =
        '${prenom.isEmpty ? '' : prenom[0]}${nom.isEmpty ? '' : nom[0]}';
    return initiales.isEmpty ? '?' : initiales.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    String? affectation;
    for (final vehicule in vehicules) {
      if (vehicule.conducteurId == conducteur.id) {
        affectation = '${vehicule.immatriculation} — ${vehicule.marqueModele}';
        break;
      }
    }
    final contact = conducteur.email.trim().isNotEmpty
        ? conducteur.email.trim()
        : (conducteur.telephone.trim().isNotEmpty
              ? conducteur.telephone.trim()
              : 'Aucun contact renseigné');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: scheme.primaryContainer,
            child: Text(
              _initiales(),
              style: TextStyle(
                color: scheme.onPrimaryContainer,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  conducteur.nomComplet,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                if (conducteur.email.trim().isNotEmpty ||
                    conducteur.telephone.trim().isNotEmpty)
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () {
                      if (conducteur.email.trim().isNotEmpty) {
                        Liens.envoyerEmail(
                          context,
                          conducteur.email,
                          sujet:
                              'Flotte & Carburant — ${conducteur.nomComplet}',
                        );
                      } else {
                        Liens.appeler(context, conducteur.telephone);
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Icon(
                            conducteur.email.trim().isNotEmpty
                                ? Icons.mail_outline
                                : Icons.phone_outlined,
                            size: 14,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              contact,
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
                  )
                else
                  Text(
                    contact,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      affectation == null
                          ? Icons.person_off_outlined
                          : Icons.local_shipping_outlined,
                      size: 15,
                      color: affectation == null
                          ? scheme.onSurfaceVariant
                          : scheme.primary,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        affectation ?? 'Aucun véhicule affecté',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: affectation == null
                              ? scheme.onSurfaceVariant
                              : scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConsommationVehicule {
  const _ConsommationVehicule({
    required this.vehicule,
    required this.litres,
    required this.distance,
    required this.l100,
  });

  final Vehicule vehicule;
  final double litres;
  final double distance;
  final double l100;
}

class _LigneConsommation extends StatelessWidget {
  const _LigneConsommation({required this.consommation});

  final _ConsommationVehicule consommation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.local_shipping_outlined,
              size: 19,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  consommation.vehicule.immatriculation,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${consommation.vehicule.marqueModele} • '
                  '${Formats.litres(consommation.litres)} pour '
                  '${Formats.nombre(consommation.distance.toInt())} km',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${Formats.decimal(consommation.l100)} L/100',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ElementSync extends StatelessWidget {
  const _ElementSync({
    required this.icone,
    required this.couleur,
    required this.libelle,
    required this.valeur,
  });

  final IconData icone;
  final Color couleur;
  final String libelle;
  final String valeur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Icon(icone, color: couleur, size: 22),
        const SizedBox(height: 6),
        Text(
          valeur,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          libelle,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
