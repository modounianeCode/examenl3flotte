import 'dart:async';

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
import '../../utils/constantes.dart';
import '../../utils/formats.dart';
import '../../widgets/badge_statut.dart';
import '../../widgets/indicateur_chargement.dart';
import '../../widgets/message_erreur.dart';
import 'detail_bon_screen.dart';
import 'scan_screen.dart';

/// Liste des bons de carburant.
/// - Gestionnaire : voit tous les bons de la flotte, avec filtres.
/// - Conducteur : ne voit que les bons rattachés à sa fiche conducteur.
class ListeBonsScreen extends StatefulWidget {
  ListeBonsScreen({
    super.key,
    required this.utilisateur,
    BonDao? bonDao,
    VehiculeDao? vehiculeDao,
    ConducteurDao? conducteurDao,
    StationDao? stationDao,
  })  : bonDao = bonDao ?? BonDao(),
        vehiculeDao = vehiculeDao ?? VehiculeDao(),
        conducteurDao = conducteurDao ?? ConducteurDao(),
        stationDao = stationDao ?? StationDao();

  final Utilisateur utilisateur;
  final BonDao bonDao;
  final VehiculeDao vehiculeDao;
  final ConducteurDao conducteurDao;
  final StationDao stationDao;

  @override
  State<ListeBonsScreen> createState() => _ListeBonsScreenState();
}

class _ListeBonsScreenState extends State<ListeBonsScreen> {
  final _rechercheController = TextEditingController();
  Timer? _debounce;

  List<BonCarburant> _bons = [];
  Map<int, Vehicule> _vehicules = {};
  Map<int, Conducteur> _conducteurs = {};
  Map<int, Station> _stations = {};
  List<Vehicule> _listeVehicules = [];
  List<Conducteur> _listeConducteurs = [];
  List<Station> _listeStations = [];

  // Filtres avancés
  String? _filtreStatut;
  String? _filtreSync;
  int? _filtreVehiculeId;
  int? _filtreConducteurId;
  int? _filtreStationId;
  DateTime? _filtreDateDebut;
  DateTime? _filtreDateFin;

  Conducteur? _conducteurCourant;
  bool _chargement = true;
  String? _erreur;

  bool get _estGestionnaire =>
      widget.utilisateur.role == Constantes.roleGestionnaire;

  int get _nombreFiltres {
    var nombre = 0;
    if (_filtreStatut != null) nombre++;
    if (_filtreSync != null) nombre++;
    if (_filtreVehiculeId != null) nombre++;
    if (!_estGestionnaire) return nombre;
    if (_filtreConducteurId != null) nombre++;
    if (_filtreStationId != null) nombre++;
    if (_filtreDateDebut != null || _filtreDateFin != null) nombre++;
    return nombre;
  }

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _rechercheController.dispose();
    super.dispose();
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
      ]);
      final vehicules = resultats[0] as List<Vehicule>;
      final conducteurs = resultats[1] as List<Conducteur>;
      final stations = resultats[2] as List<Station>;

      Conducteur? conducteurCourant;
      if (!_estGestionnaire) {
        final email = widget.utilisateur.email.trim().toLowerCase();
        for (final conducteur in conducteurs) {
          if (conducteur.email.trim().toLowerCase() == email &&
              email.isNotEmpty) {
            conducteurCourant = conducteur;
            break;
          }
        }
      }

      List<BonCarburant> bons = [];
      if (_estGestionnaire || conducteurCourant != null) {
        final dateFin = _filtreDateFin == null
            ? null
            : DateTime(
                _filtreDateFin!.year,
                _filtreDateFin!.month,
                _filtreDateFin!.day,
                23,
                59,
                59,
                999,
              );
        bons = await widget.bonDao.lister(
          dateDebut: _filtreDateDebut == null
              ? null
              : DateTime(
                  _filtreDateDebut!.year,
                  _filtreDateDebut!.month,
                  _filtreDateDebut!.day,
                ),
          dateFin: dateFin,
          vehiculeId: _filtreVehiculeId,
          conducteurId: _estGestionnaire
              ? _filtreConducteurId
              : conducteurCourant!.id,
          stationId: _estGestionnaire ? _filtreStationId : null,
          statut: _filtreStatut,
          statutSync: _filtreSync,
          recherche: _rechercheController.text.trim().isEmpty
              ? null
              : _rechercheController.text.trim(),
        );
      }

      if (!mounted) return;
      setState(() {
        _listeVehicules = vehicules;
        _listeConducteurs = conducteurs;
        _listeStations = stations;
        _vehicules = {
          for (final vehicule in vehicules)
            if (vehicule.id != null) vehicule.id!: vehicule,
        };
        _conducteurs = {
          for (final conducteur in conducteurs)
            if (conducteur.id != null) conducteur.id!: conducteur,
        };
        _stations = {
          for (final station in stations)
            if (station.id != null) station.id!: station,
        };
        _conducteurCourant = conducteurCourant;
        _bons = bons;
        _chargement = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Impossible de charger les bons de carburant.';
        _chargement = false;
      });
    }
  }

  void _rechercher(String valeur) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _charger);
  }

  Future<void> _ouvrirFiltres() async {
    final applique = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          final theme = Theme.of(context);
          Future<void> choisirDate({required bool debut}) async {
            final initiale = (debut ? _filtreDateDebut : _filtreDateFin) ??
                DateTime.now();
            final choisie = await showDatePicker(
              context: context,
              initialDate: initiale,
              firstDate: DateTime(2000),
              lastDate: DateTime.now().add(const Duration(days: 365)),
            );
            if (choisie == null) return;
            setSheetState(() {
              if (debut) {
                _filtreDateDebut = choisie;
              } else {
                _filtreDateFin = choisie;
              }
            });
            setState(() {});
          }

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Filtrer les bons',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      key: ValueKey('statut-${_filtreStatut ?? 'tous'}'),
                      initialValue: _filtreStatut ?? '',
                      decoration: const InputDecoration(
                        labelText: 'Statut du bon',
                        prefixIcon: Icon(Icons.flag_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<String>(
                          value: '',
                          child: Text('Tous les statuts'),
                        ),
                        ...Constantes.statuts.map(
                          (statut) => DropdownMenuItem(
                            value: statut,
                            child: Text(Constantes.libelleStatut(statut)),
                          ),
                        ),
                      ],
                      onChanged: (valeur) {
                        setSheetState(() {
                          _filtreStatut =
                              valeur == null || valeur.isEmpty ? null : valeur;
                        });
                        setState(() {});
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: ValueKey('sync-${_filtreSync ?? 'tous'}'),
                      initialValue: _filtreSync ?? '',
                      decoration: const InputDecoration(
                        labelText: 'Synchronisation',
                        prefixIcon: Icon(Icons.cloud_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<String>(
                          value: '',
                          child: Text('Toutes les synchronisations'),
                        ),
                        DropdownMenuItem(
                          value: Constantes.syncEnAttente,
                          child: Text(
                            Constantes.libelleSync(Constantes.syncEnAttente),
                          ),
                        ),
                        DropdownMenuItem(
                          value: Constantes.syncSynchronise,
                          child: Text(
                            Constantes.libelleSync(Constantes.syncSynchronise),
                          ),
                        ),
                        DropdownMenuItem(
                          value: Constantes.syncEchec,
                          child: Text(
                            Constantes.libelleSync(Constantes.syncEchec),
                          ),
                        ),
                      ],
                      onChanged: (valeur) {
                        setSheetState(() {
                          _filtreSync =
                              valeur == null || valeur.isEmpty ? null : valeur;
                        });
                        setState(() {});
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      key: ValueKey('vehicule-${_filtreVehiculeId ?? 0}'),
                      initialValue: _filtreVehiculeId ?? 0,
                      decoration: const InputDecoration(
                        labelText: 'Véhicule',
                        prefixIcon: Icon(Icons.local_shipping_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<int>(
                          value: 0,
                          child: Text('Tous les véhicules'),
                        ),
                        ..._listeVehicules
                            .where((v) => v.id != null)
                            .map(
                              (vehicule) => DropdownMenuItem(
                                value: vehicule.id,
                                child: Text(
                                  '${vehicule.immatriculation} — ${vehicule.marqueModele}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                      ],
                      onChanged: (valeur) {
                        setSheetState(() {
                          _filtreVehiculeId =
                              valeur == null || valeur == 0 ? null : valeur;
                        });
                        setState(() {});
                      },
                    ),
                    if (_estGestionnaire) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        key: ValueKey(
                          'conducteur-${_filtreConducteurId ?? 0}',
                        ),
                        initialValue: _filtreConducteurId ?? 0,
                        decoration: const InputDecoration(
                          labelText: 'Conducteur',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        items: [
                          const DropdownMenuItem<int>(
                            value: 0,
                            child: Text('Tous les conducteurs'),
                          ),
                          ..._listeConducteurs
                              .where((c) => c.id != null)
                              .map(
                                (conducteur) => DropdownMenuItem(
                                  value: conducteur.id,
                                  child: Text(
                                    conducteur.nomComplet,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                        ],
                        onChanged: (valeur) {
                          setSheetState(() {
                            _filtreConducteurId =
                                valeur == null || valeur == 0 ? null : valeur;
                          });
                          setState(() {});
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        key: ValueKey('station-${_filtreStationId ?? 0}'),
                        initialValue: _filtreStationId ?? 0,
                        decoration: const InputDecoration(
                          labelText: 'Station-service',
                          prefixIcon: Icon(Icons.local_gas_station_outlined),
                        ),
                        items: [
                          const DropdownMenuItem<int>(
                            value: 0,
                            child: Text('Toutes les stations'),
                          ),
                          ..._listeStations
                              .where((s) => s.id != null)
                              .map(
                                (station) => DropdownMenuItem(
                                  value: station.id,
                                  child: Text(
                                    '${station.nom} (${station.ville})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                        ],
                        onChanged: (valeur) {
                          setSheetState(() {
                            _filtreStationId =
                                valeur == null || valeur == 0 ? null : valeur;
                          });
                          setState(() {});
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => choisirDate(debut: true),
                              icon: const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                              ),
                              label: Text(
                                _filtreDateDebut == null
                                    ? 'Date début'
                                    : Formats.date(_filtreDateDebut!),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => choisirDate(debut: false),
                              icon: const Icon(
                                Icons.event_outlined,
                                size: 18,
                              ),
                              label: Text(
                                _filtreDateFin == null
                                    ? 'Date fin'
                                    : Formats.date(_filtreDateFin!),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              setSheetState(() {
                                _filtreStatut = null;
                                _filtreSync = null;
                                _filtreVehiculeId = null;
                                _filtreConducteurId = null;
                                _filtreStationId = null;
                                _filtreDateDebut = null;
                                _filtreDateFin = null;
                              });
                              setState(() {});
                            },
                            child: const Text('Réinitialiser'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => Navigator.of(context).pop(true),
                            child: const Text('Appliquer'),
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
    );
    if (applique == true) await _charger();
  }

  Future<void> _ouvrirDetail(BonCarburant bon) async {
    if (bon.id == null) return;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DetailBonScreen(
          bonId: bon.id!,
          utilisateur: widget.utilisateur,
          bonDao: widget.bonDao,
          vehiculeDao: widget.vehiculeDao,
          conducteurDao: widget.conducteurDao,
          stationDao: widget.stationDao,
        ),
      ),
    );
    await _charger();
  }

  Future<void> _scanner() async {
    final enregistre = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ScanScreen(utilisateur: widget.utilisateur),
      ),
    );
    if (enregistre == true) await _charger();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final conducteurNonLie =
        !_estGestionnaire && !_chargement && _conducteurCourant == null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_estGestionnaire ? 'Bons de carburant' : 'Mes bons'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _chargement ? null : _charger,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _chargement ? null : _scanner,
        icon: const Icon(Icons.document_scanner_outlined),
        label: const Text('Scanner'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _rechercheController,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'N° de bon, véhicule, conducteur, station...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _rechercheController.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Effacer la recherche',
                                onPressed: () {
                                  _rechercheController.clear();
                                  _charger();
                                  setState(() {});
                                },
                                icon: const Icon(Icons.close),
                              ),
                      ),
                      onChanged: (valeur) {
                        setState(() {});
                        _rechercher(valeur);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Badge(
                    isLabelVisible: _nombreFiltres > 0,
                    label: Text('$_nombreFiltres'),
                    child: IconButton.filledTonal(
                      tooltip: 'Filtrer',
                      onPressed: _chargement ? null : _ouvrirFiltres,
                      icon: const Icon(Icons.filter_list),
                    ),
                  ),
                ],
              ),
            ),
            if (_nombreFiltres > 0 && !conducteurNonLie)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$_nombreFiltres filtre${_nombreFiltres > 1 ? 's' : ''} actif${_nombreFiltres > 1 ? 's' : ''}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _filtreStatut = null;
                          _filtreSync = null;
                          _filtreVehiculeId = null;
                          _filtreConducteurId = null;
                          _filtreStationId = null;
                          _filtreDateDebut = null;
                          _filtreDateFin = null;
                        });
                        _charger();
                      },
                      child: const Text('Tout effacer'),
                    ),
                  ],
                ),
              ),
            if (_erreur != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: MessageErreur(message: _erreur),
              ),
            Expanded(
              child: _chargement
                  ? const IndicateurChargement(
                      message: 'Chargement des bons de carburant...',
                    )
                  : conducteurNonLie
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.person_search_outlined,
                                  size: 56,
                                  color: scheme.primary,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Fiche conducteur introuvable',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Aucune fiche conducteur ne correspond à votre adresse e-mail '
                                  '(${widget.utilisateur.email}). Demandez au gestionnaire '
                                  'de créer votre fiche avec cet e-mail pour consulter vos bons.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium,
                                ),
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
                          child: _bons.isEmpty
                              ? ListView(
                                  padding: const EdgeInsets.all(24),
                                  children: [
                                    const SizedBox(height: 48),
                                    Icon(
                                      Icons.receipt_long_outlined,
                                      size: 56,
                                      color: scheme.primary,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      'Aucun bon de carburant',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _rechercheController.text.trim().isNotEmpty ||
                                              _nombreFiltres > 0
                                          ? 'Aucun bon ne correspond à votre recherche ou à vos filtres.'
                                          : 'Scannez un ticket ou saisissez un bon manuellement pour commencer.',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(color: Colors.black54),
                                    ),
                                    const SizedBox(height: 16),
                                    FilledButton.icon(
                                      onPressed: _scanner,
                                      icon: const Icon(
                                        Icons.document_scanner_outlined,
                                      ),
                                      label: const Text('Scanner un ticket'),
                                    ),
                                  ],
                                )
                              : ListView(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    8,
                                    16,
                                    96,
                                  ),
                                  children: [
                                    _ResumeBons(bons: _bons),
                                    const SizedBox(height: 8),
                                    ..._bons.map(_construireCarte),
                                  ],
                                ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construireCarte(BonCarburant bon) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final vehicule = _vehicules[bon.vehiculeId];
    final conducteur = _conducteurs[bon.conducteurId];
    final station = _stations[bon.stationId];

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _ouvrirDetail(bon),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.receipt_long_outlined, color: scheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bon.numeroBon,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          Formats.dateHeure(bon.dateHeure),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  BadgeStatut(statut: bon.statut, compact: true),
                ],
              ),
              const SizedBox(height: 10),
              _LigneBon(
                icone: Icons.local_shipping_outlined,
                texte: vehicule == null
                    ? 'Véhicule #${bon.vehiculeId}'
                    : '${vehicule.immatriculation} — ${vehicule.marqueModele}',
              ),
              _LigneBon(
                icone: Icons.person_outline,
                texte: conducteur?.nomComplet ??
                    'Conducteur #${bon.conducteurId}',
              ),
              _LigneBon(
                icone: Icons.local_gas_station_outlined,
                texte: station == null
                    ? 'Station #${bon.stationId}'
                    : '${station.nom} (${station.ville})',
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _PuceInfo(
                          texte:
                              '${Formats.litres(bon.litres)} • ${Constantes.libelleCarburant(bon.typeCarburant)}',
                        ),
                        _PuceInfo(
                          texte:
                              '${Formats.nombre(bon.kilometrage.toInt())} km',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    Formats.fcfa(bon.montant),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    bon.statutSync == Constantes.syncSynchronise
                        ? Icons.cloud_done_outlined
                        : bon.statutSync == Constantes.syncEchec
                            ? Icons.cloud_off_outlined
                            : Icons.cloud_upload_outlined,
                    size: 16,
                    color: bon.statutSync == Constantes.syncSynchronise
                        ? Colors.green
                        : bon.statutSync == Constantes.syncEchec
                            ? Colors.red
                            : Colors.orange,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      Constantes.libelleSync(bon.statutSync),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.black54,
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 20),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResumeBons extends StatelessWidget {
  const _ResumeBons({required this.bons});

  final List<BonCarburant> bons;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final litres = bons.fold<double>(0, (total, bon) => total + bon.litres);
    final montant = bons.fold<double>(0, (total, bon) => total + bon.montant);
    final enAttente = bons
        .where((bon) => bon.statut == Constantes.statutEnAttente)
        .length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ElementResume(
              libelle: 'Bons',
              valeur: '${bons.length}',
            ),
          ),
          Expanded(
            child: _ElementResume(
              libelle: 'Litres',
              valeur: Formats.litres(litres),
            ),
          ),
          Expanded(
            child: _ElementResume(
              libelle: 'Montant',
              valeur: Formats.fcfa(montant),
            ),
          ),
          if (enAttente > 0)
            Expanded(
              child: _ElementResume(
                libelle: 'À valider',
                valeur: '$enAttente',
              ),
            ),
        ],
      ),
    );
  }
}

class _ElementResume extends StatelessWidget {
  const _ElementResume({required this.libelle, required this.valeur});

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
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          libelle,
          style: theme.textTheme.labelSmall?.copyWith(color: Colors.black54),
        ),
      ],
    );
  }
}

class _LigneBon extends StatelessWidget {
  const _LigneBon({required this.icone, required this.texte});

  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icone, size: 16, color: Colors.black54),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texte,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _PuceInfo extends StatelessWidget {
  const _PuceInfo({required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        texte,
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
