import 'package:material_ui/material_ui.dart';

import '../../database/station_dao.dart';
import '../../models/station.dart';
import '../../services/sync_service.dart';
import '../../widgets/indicateur_chargement.dart';
import '../../widgets/message_erreur.dart';
import 'form_station_screen.dart';

/// Liste des stations-service avec recherche, ajout, modification et
/// activation/désactivation (réservé au gestionnaire).
class ListeStationsScreen extends StatefulWidget {
  ListeStationsScreen({super.key, StationDao? stationDao})
      : stationDao = stationDao ?? StationDao();

  final StationDao stationDao;

  @override
  State<ListeStationsScreen> createState() => _ListeStationsScreenState();
}

class _ListeStationsScreenState extends State<ListeStationsScreen> {
  final _rechercheController = TextEditingController();

  List<Station> _stations = [];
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

  List<Station> get _stationsFiltrees {
    final terme = _rechercheController.text.trim().toLowerCase();
    if (terme.isEmpty) return _stations;
    return _stations.where((station) {
      return station.nom.toLowerCase().contains(terme) ||
          station.ville.toLowerCase().contains(terme) ||
          station.adresse.toLowerCase().contains(terme);
    }).toList();
  }

  Future<void> _charger() async {
    setState(() {
      _chargement = true;
      _erreur = null;
    });
    try {
      final stations = await widget.stationDao.lister();
      if (!mounted) return;
      setState(() {
        _stations = stations;
        _chargement = false;
      });
    } catch (erreur) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Impossible de charger les stations : $erreur';
        _chargement = false;
      });
    }
  }

  Future<void> _ajouter() async {
    final enregistre = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FormStationScreen(stationDao: widget.stationDao),
      ),
    );
    if (enregistre == true) {
      await _charger();
    }
  }

  Future<void> _modifier(Station station) async {
    final enregistre = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FormStationScreen(
          stationDao: widget.stationDao,
          station: station,
        ),
      ),
    );
    if (enregistre == true) {
      await _charger();
    }
  }

  Future<void> _changerActif(Station station) async {
    if (_actionEnCours || station.id == null) return;
    final nouvelEtat = !station.actif;
    final confirmation = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(nouvelEtat ? 'Activer la station' : 'Désactiver la station'),
        content: Text(
          nouvelEtat
              ? 'Voulez-vous réactiver « ${station.nom} » ?'
              : 'Voulez-vous désactiver « ${station.nom} » ? '
                  'Elle ne sera plus proposée lors de la saisie des bons.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(nouvelEtat ? 'Activer' : 'Désactiver'),
          ),
        ],
      ),
    );
    if (confirmation != true || !mounted) return;

    setState(() => _actionEnCours = true);
    try {
      await widget.stationDao.changerActif(station.id!, nouvelEtat);
      SyncService.lancerEnArrierePlan();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nouvelEtat
                ? 'Station « ${station.nom} » activée.'
                : 'Station « ${station.nom} » désactivée.',
          ),
        ),
      );
      await _charger();
    } catch (erreur) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Action impossible : $erreur')),
      );
    } finally {
      if (mounted) setState(() => _actionEnCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stations-service'),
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
                  hintText: 'Rechercher une station, une ville...',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Expanded(
              child: _chargement
                  ? const IndicateurChargement(message: 'Chargement des stations...')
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
                      : _stationsFiltrees.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  _stations.isEmpty
                                      ? 'Aucune station enregistrée.'
                                      : 'Aucune station ne correspond à votre recherche.',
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
                                itemCount: _stationsFiltrees.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final station = _stationsFiltrees[index];
                                  return _CarteStation(
                                    station: station,
                                    onModifier: () => _modifier(station),
                                    onBasculerActif: () => _changerActif(station),
                                    couleurPrimaire: scheme.primary,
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

class _CarteStation extends StatelessWidget {
  const _CarteStation({
    required this.station,
    required this.onModifier,
    required this.onBasculerActif,
    required this.couleurPrimaire,
  });

  final Station station;
  final VoidCallback onModifier;
  final VoidCallback onBasculerActif;
  final Color couleurPrimaire;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final desactivee = !station.actif;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          onTap: onModifier,
          leading: CircleAvatar(
            backgroundColor: desactivee
                ? Colors.grey.shade200
                : couleurPrimaire.withValues(alpha: 0.12),
            child: Icon(
              Icons.local_gas_station_outlined,
              color: desactivee ? Colors.grey : couleurPrimaire,
            ),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  station.nom,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: desactivee ? Colors.black54 : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: station.actif
                      ? Colors.green.shade50
                      : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  station.actif ? 'Active' : 'Inactive',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: station.actif
                        ? Colors.green.shade800
                        : Colors.grey.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${station.ville} • ${station.adresse}'),
                if (station.contact.trim().isNotEmpty)
                  Text(
                    station.contact,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.black54,
                    ),
                  ),
              ],
            ),
          ),
          trailing: PopupMenuButton<String>(
            tooltip: 'Actions',
            onSelected: (action) {
              if (action == 'modifier') onModifier();
              if (action == 'actif') onBasculerActif();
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
              PopupMenuItem(
                value: 'actif',
                child: ListTile(
                  leading: Icon(
                    station.actif
                        ? Icons.toggle_on_outlined
                        : Icons.toggle_off_outlined,
                  ),
                  title: Text(station.actif ? 'Désactiver' : 'Activer'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
