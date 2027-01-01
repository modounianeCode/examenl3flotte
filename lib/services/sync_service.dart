import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/bon_dao.dart';
import '../database/conducteur_dao.dart';
import '../database/db_helper.dart';
import '../database/station_dao.dart';
import '../database/utilisateur_dao.dart';
import '../database/vehicule_dao.dart';
import '../models/affectation.dart';
import '../models/bon_carburant.dart';
import '../models/conducteur.dart';
import '../models/station.dart';
import '../models/utilisateur.dart';
import '../models/vehicule.dart';
import '../utils/constantes.dart';
import 'auth_service.dart';

/// Résultat d'une synchronisation locale <-> Firestore.
class ResultatSync {
  const ResultatSync({
    required this.envoyes,
    required this.recuperes,
    required this.echecs,
    required this.erreurs,
    this.message,
  });

  final int envoyes;
  final int recuperes;
  final int echecs;
  final List<String> erreurs;
  final String? message;

  bool get estSucces => echecs == 0 && message == null;

  bool get estHorsLigne => message == 'Hors ligne';

  String get resume {
    if (message != null) return message!;
    if (echecs > 0) {
      return 'Synchronisation partielle : $envoyes envoyé(s), '
          '$recuperes récupéré(s), $echecs échec(s).';
    }
    return 'Synchronisation terminée : $envoyes envoyé(s), '
        '$recuperes récupéré(s).';
  }
}

class _CompteurSync {
  int envoyes = 0;
  int recuperes = 0;
  int echecs = 0;
  final List<String> erreurs = [];

  void ajouterEchec(String message) {
    echecs++;
    if (!erreurs.contains(message)) erreurs.add(message);
  }
}

/// Synchronisation hors ligne :
/// - les écrans et DAO travaillent uniquement sur SQLite ;
/// - ce service pousse les données locales vers Firestore puis récupère les
///   données distantes dans SQLite quand le réseau est disponible.
class SyncService {
  SyncService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    Connectivity? connectivity,
    DbHelper? dbHelper,
    UtilisateurDao? utilisateurDao,
    StationDao? stationDao,
    ConducteurDao? conducteurDao,
    VehiculeDao? vehiculeDao,
    BonDao? bonDao,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _connectivity = connectivity ?? Connectivity(),
       _dbHelper = dbHelper ?? DbHelper.instance,
       _utilisateurDao = utilisateurDao ?? UtilisateurDao(),
       _stationDao = stationDao ?? StationDao(),
       _conducteurDao = conducteurDao ?? ConducteurDao(),
       _vehiculeDao = vehiculeDao ?? VehiculeDao(),
       _bonDao = bonDao ?? BonDao();

  static final SyncService instance = SyncService();

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final Connectivity _connectivity;
  final DbHelper _dbHelper;
  final UtilisateurDao _utilisateurDao;
  final StationDao _stationDao;
  final ConducteurDao _conducteurDao;
  final VehiculeDao _vehiculeDao;
  final BonDao _bonDao;

  bool _enCours = false;
  StreamSubscription<List<ConnectivityResult>>? _abonnementReseau;

  bool get enCours => _enCours;

  /// Indique si un réseau (hors `none`) est disponible.
  Future<bool> estConnecte() async {
    final resultats = await _connectivity.checkConnectivity();
    return resultats.any((resultat) => resultat != ConnectivityResult.none);
  }

  /// Écoute les changements réseau et relance automatiquement la
  /// synchronisation au retour de la connexion.
  void demarrerEcouteReseau() {
    _abonnementReseau ??= _connectivity.onConnectivityChanged.listen((
      resultats,
    ) {
      final connecte = resultats.any(
        (resultat) => resultat != ConnectivityResult.none,
      );
      if (connecte) {
        unawaited(synchroniser());
      }
    });
  }

  Future<void> arreterEcouteReseau() async {
    await _abonnementReseau?.cancel();
    _abonnementReseau = null;
  }

  /// Synchronisation silencieuse déclenchée après une écriture locale.
  static void lancerEnArrierePlan() {
    unawaited(instance.synchroniser());
  }

  /// Synchronise SQLite et Firestore.
  Future<ResultatSync> synchroniser({Utilisateur? utilisateur}) async {
    if (_enCours) {
      return const ResultatSync(
        envoyes: 0,
        recuperes: 0,
        echecs: 0,
        erreurs: [],
        message: 'Synchronisation déjà en cours',
      );
    }

    final user = _auth.currentUser;
    if (user == null) {
      return const ResultatSync(
        envoyes: 0,
        recuperes: 0,
        echecs: 0,
        erreurs: [],
        message: 'Non connecté',
      );
    }

    final connecte = await estConnecte();
    if (!connecte) {
      return const ResultatSync(
        envoyes: 0,
        recuperes: 0,
        echecs: 0,
        erreurs: [],
        message: 'Hors ligne',
      );
    }

    final profil = utilisateur ?? await _utilisateurDao.trouverParUid(user.uid);
    if (profil == null) {
      return const ResultatSync(
        envoyes: 0,
        recuperes: 0,
        echecs: 0,
        erreurs: [],
        message: 'Profil utilisateur introuvable',
      );
    }

    _enCours = true;
    final compteur = _CompteurSync();
    try {
      final estGestionnaire = profil.role == Constantes.roleGestionnaire;

      if (estGestionnaire) {
        await _executer(() => _envoyerStations(compteur), compteur, 'stations');
        await _executer(
          () => _envoyerConducteurs(compteur),
          compteur,
          'conducteurs',
        );
        await _executer(
          () => _envoyerVehicules(compteur),
          compteur,
          'véhicules',
        );
        await _executer(
          () => _envoyerAffectations(compteur),
          compteur,
          'affectations',
        );
      }

      await _executer(() => _envoyerBons(compteur, profil), compteur, 'bons');

      await _executer(
        () => _recupererStations(compteur),
        compteur,
        'stations distantes',
      );
      await _executer(
        () => _recupererConducteurs(compteur),
        compteur,
        'conducteurs distants',
      );
      await _executer(
        () => _recupererVehicules(compteur),
        compteur,
        'véhicules distants',
      );
      await _executer(
        () => _recupererAffectations(compteur),
        compteur,
        'affectations distantes',
      );
      await _executer(
        () => _recupererBons(compteur, profil),
        compteur,
        'bons distants',
      );

      return ResultatSync(
        envoyes: compteur.envoyes,
        recuperes: compteur.recuperes,
        echecs: compteur.echecs,
        erreurs: List.unmodifiable(compteur.erreurs),
      );
    } catch (erreur) {
      return ResultatSync(
        envoyes: compteur.envoyes,
        recuperes: compteur.recuperes,
        echecs: compteur.echecs + 1,
        erreurs: [AuthService.traduireErreur(erreur)],
      );
    } finally {
      _enCours = false;
    }
  }

  Future<void> _executer(
    Future<void> Function() action,
    _CompteurSync compteur,
    String libelle,
  ) async {
    try {
      await action();
    } catch (erreur) {
      compteur.ajouterEchec('$libelle : ${AuthService.traduireErreur(erreur)}');
    }
  }

  // ---------------------------------------------------------------------
  // Envoi local -> Firestore
  // ---------------------------------------------------------------------

  Future<void> _envoyerStations(_CompteurSync compteur) async {
    final stations = await _stationDao.lister();
    for (final station in stations) {
      if (station.id == null) continue;
      try {
        await _firestore
            .collection(Constantes.collectionStations)
            .doc(_codeStation(station))
            .set({
              ...station.toFirestoreMap(),
              'id_local': station.id,
              'code': _codeStation(station),
            }, SetOptions(merge: true));
        compteur.envoyes++;
      } catch (_) {
        compteur.ajouterEchec('Station ${station.nom} non envoyée.');
      }
    }
  }

  Future<void> _envoyerConducteurs(_CompteurSync compteur) async {
    final conducteurs = await _conducteurDao.lister();
    for (final conducteur in conducteurs) {
      if (conducteur.id == null) continue;
      try {
        await _firestore
            .collection(Constantes.collectionConducteurs)
            .doc(_idConducteur(conducteur))
            .set({
              ...conducteur.toFirestoreMap(),
              'id_local': conducteur.id,
            }, SetOptions(merge: true));
        compteur.envoyes++;
      } catch (_) {
        compteur.ajouterEchec(
          'Conducteur ${conducteur.nomComplet} non envoyé.',
        );
      }
    }
  }

  Future<void> _envoyerVehicules(_CompteurSync compteur) async {
    final vehicules = await _vehiculeDao.lister();
    final conducteursParId = {
      for (final conducteur in await _conducteurDao.lister())
        if (conducteur.id != null) conducteur.id!: conducteur,
    };
    for (final vehicule in vehicules) {
      if (vehicule.id == null) continue;
      try {
        final conducteur = vehicule.conducteurId == null
            ? null
            : conducteursParId[vehicule.conducteurId];
        await _firestore
            .collection(Constantes.collectionVehicules)
            .doc(_idVehicule(vehicule))
            .set({
              ...vehicule.toFirestoreMap(),
              'id_local': vehicule.id,
              'conducteur_email': conducteur?.email ?? '',
            }, SetOptions(merge: true));
        compteur.envoyes++;
      } catch (_) {
        compteur.ajouterEchec(
          'Véhicule ${vehicule.immatriculation} non envoyé.',
        );
      }
    }
  }

  Future<void> _envoyerAffectations(_CompteurSync compteur) async {
    final db = await _dbHelper.database;
    final lignes = await db.query('affectations');
    final vehiculesParId = {
      for (final vehicule in await _vehiculeDao.lister())
        if (vehicule.id != null) vehicule.id!: vehicule,
    };
    final conducteursParId = {
      for (final conducteur in await _conducteurDao.lister())
        if (conducteur.id != null) conducteur.id!: conducteur,
    };

    for (final ligne in lignes) {
      try {
        final affectation = Affectation.fromSqliteMap(ligne);
        final vehicule = vehiculesParId[affectation.vehiculeId];
        final conducteur = conducteursParId[affectation.conducteurId];
        if (vehicule == null || conducteur == null) continue;
        await _firestore
            .collection(Constantes.collectionAffectations)
            .doc(_idAffectation(affectation, vehicule, conducteur))
            .set({
              ...affectation.toFirestoreMap(),
              'id_local': affectation.id,
              'vehicule_immatriculation': vehicule.immatriculation,
              'conducteur_email': conducteur.email,
              'conducteur_nom': conducteur.nom,
              'conducteur_prenom': conducteur.prenom,
              'conducteur_telephone': conducteur.telephone,
            }, SetOptions(merge: true));
        compteur.envoyes++;
      } catch (_) {
        compteur.ajouterEchec('Affectation non envoyée.');
      }
    }
  }

  Future<void> _envoyerBons(_CompteurSync compteur, Utilisateur profil) async {
    final estGestionnaire = profil.role == Constantes.roleGestionnaire;
    final bons = await _bonDao.lister();
    final stationsParId = {
      for (final station in await _stationDao.lister())
        if (station.id != null) station.id!: station,
    };
    final conducteursParId = {
      for (final conducteur in await _conducteurDao.lister())
        if (conducteur.id != null) conducteur.id!: conducteur,
    };
    final vehiculesParId = {
      for (final vehicule in await _vehiculeDao.lister())
        if (vehicule.id != null) vehicule.id!: vehicule,
    };

    for (final bon in bons) {
      if (bon.id == null) continue;
      if (bon.statutSync == Constantes.syncSynchronise) continue;
      if (!estGestionnaire) {
        final conducteur = conducteursParId[bon.conducteurId];
        if (conducteur == null ||
            conducteur.email.trim().toLowerCase() !=
                profil.email.trim().toLowerCase()) {
          continue;
        }
      }

      try {
        final station = stationsParId[bon.stationId];
        final conducteur = conducteursParId[bon.conducteurId];
        final vehicule = vehiculesParId[bon.vehiculeId];
        final bonDocId = _idBon(bon);

        final donnees = <String, Object?>{
          ...bon.toFirestoreMap(),
          'id_local': bon.id,
          'station_code': station == null ? '' : _codeStation(station),
          'conducteur_email': (conducteur?.email ?? '').trim().toLowerCase(),
          'conducteur_nom': conducteur?.nom ?? '',
          'conducteur_prenom': conducteur?.prenom ?? '',
          'vehicule_immatriculation': vehicule?.immatriculation ?? '',
          'vehicule_marque_modele': vehicule?.marqueModele ?? '',
          'updated_at': FieldValue.serverTimestamp(),
          'statut_sync': Constantes.syncSynchronise,
        };

        await _firestore
            .collection(Constantes.collectionBons)
            .doc(bonDocId)
            .set(donnees, SetOptions(merge: true));

        final chemin = bon.cheminImage;
        if (chemin != null && chemin.isNotEmpty) {
          final fichier = File(chemin);
          if (await fichier.exists()) {
            final octets = await fichier.readAsBytes();
            if (octets.length > 1024 * 1024) {
              throw Exception(
                'Image du bon ${bon.numeroBon} supérieure à 1 Mio.',
              );
            }
            await _firestore
                .collection(Constantes.collectionBonsImages)
                .doc(bonDocId)
                .set({
                  'numero_bon': bon.numeroBon,
                  'conducteur_email': (conducteur?.email ?? '')
                      .trim()
                      .toLowerCase(),
                  'mime': _mimeDepuisChemin(chemin),
                  'taille': octets.length,
                  'image_base64': base64Encode(octets),
                  'updated_at': FieldValue.serverTimestamp(),
                }, SetOptions(merge: true));
          }
        }

        await _bonDao.mettreAJourStatutSync(
          bon.id!,
          Constantes.syncSynchronise,
        );
        compteur.envoyes++;
      } catch (_) {
        if (bon.id != null) {
          await _bonDao.mettreAJourStatutSync(bon.id!, Constantes.syncEchec);
        }
        compteur.ajouterEchec('Bon ${bon.numeroBon} non envoyé.');
      }
    }
  }

  // ---------------------------------------------------------------------
  // Récupération Firestore -> local
  // ---------------------------------------------------------------------

  Future<void> _recupererStations(_CompteurSync compteur) async {
    final snapshot = await _firestore
        .collection(Constantes.collectionStations)
        .get();
    for (final doc in snapshot.docs) {
      try {
        final data = doc.data();
        final stations = await _stationDao.lister();
        Station? existante;
        for (final station in stations) {
          if (_codeStation(station) == doc.id ||
              (station.id != null && station.id == data['id_local'])) {
            existante = station;
            break;
          }
        }
        if (existante == null) {
          final station = Station.fromFirestoreMap(0, data);
          await _stationDao.inserer(
            Station(
              nom: station.nom,
              ville: station.ville,
              adresse: station.adresse,
              contact: station.contact,
              actif: station.actif,
            ),
          );
          compteur.recuperes++;
        } else {
          final distante = Station.fromFirestoreMap(existante.id!, data);
          if (distante.toSqliteMap().toString() !=
              existante.toSqliteMap().toString()) {
            await _stationDao.modifier(distante);
            compteur.recuperes++;
          }
        }
      } catch (_) {
        compteur.ajouterEchec('Station distante illisible.');
      }
    }
  }

  Future<void> _recupererConducteurs(_CompteurSync compteur) async {
    final snapshot = await _firestore
        .collection(Constantes.collectionConducteurs)
        .get();
    for (final doc in snapshot.docs) {
      try {
        final data = doc.data();
        final conducteurs = await _conducteurDao.lister();
        Conducteur? existant;
        for (final conducteur in conducteurs) {
          final memeEmail =
              conducteur.email.trim().isNotEmpty &&
              conducteur.email.trim().toLowerCase() ==
                  doc.id.trim().toLowerCase();
          final memeId =
              conducteur.id != null && conducteur.id == data['id_local'];
          if (memeEmail || memeId) {
            existant = conducteur;
            break;
          }
        }
        if (existant == null) {
          final conducteur = Conducteur.fromFirestoreMap(0, data);
          await _conducteurDao.inserer(
            Conducteur(
              nom: conducteur.nom,
              prenom: conducteur.prenom,
              telephone: conducteur.telephone,
              email: conducteur.email,
              numeroPermis: conducteur.numeroPermis,
            ),
          );
          compteur.recuperes++;
        } else {
          final distant = Conducteur.fromFirestoreMap(existant.id!, data);
          if (distant.toSqliteMap().toString() !=
              existant.toSqliteMap().toString()) {
            await _conducteurDao.modifier(distant);
            compteur.recuperes++;
          }
        }
      } catch (_) {
        compteur.ajouterEchec('Conducteur distant illisible.');
      }
    }
  }

  Future<void> _recupererVehicules(_CompteurSync compteur) async {
    final snapshot = await _firestore
        .collection(Constantes.collectionVehicules)
        .get();
    for (final doc in snapshot.docs) {
      try {
        final data = doc.data();
        final vehicules = await _vehiculeDao.lister();
        Vehicule? existant;
        for (final vehicule in vehicules) {
          if (_idVehicule(vehicule) == doc.id ||
              (vehicule.id != null && vehicule.id == data['id_local'])) {
            existant = vehicule;
            break;
          }
        }
        final conducteur = await _conducteurDao.trouverParEmail(
          (data['conducteur_email'] ?? '') as String,
        );
        var distant = Vehicule.fromFirestoreMap(existant?.id ?? 0, data);
        if (conducteur?.id != null) {
          distant = distant.copyWith(conducteurId: conducteur!.id);
        }
        if (existant == null) {
          await _vehiculeDao.inserer(
            Vehicule(
              immatriculation: distant.immatriculation,
              marqueModele: distant.marqueModele,
              type: distant.type,
              carburant: distant.carburant,
              capaciteReservoir: distant.capaciteReservoir,
              kilometrage: distant.kilometrage,
              etat: distant.etat,
              conducteurId: distant.conducteurId,
            ),
          );
          compteur.recuperes++;
        } else if (distant.toSqliteMap().toString() !=
            existant.toSqliteMap().toString()) {
          await _vehiculeDao.modifier(distant);
          compteur.recuperes++;
        }
      } catch (_) {
        compteur.ajouterEchec('Véhicule distant illisible.');
      }
    }
  }

  Future<void> _recupererAffectations(_CompteurSync compteur) async {
    final snapshot = await _firestore
        .collection(Constantes.collectionAffectations)
        .get();
    final db = await _dbHelper.database;
    final vehicules = await _vehiculeDao.lister();
    final conducteurs = await _conducteurDao.lister();

    for (final doc in snapshot.docs) {
      try {
        final data = doc.data();
        final immat = _normaliserImmat(
          (data['vehicule_immatriculation'] ?? '') as String,
        );
        final email = ((data['conducteur_email'] ?? '') as String)
            .trim()
            .toLowerCase();

        int? vehiculeId = vehicules
            .where((v) => _normaliserImmat(v.immatriculation) == immat)
            .map((v) => v.id)
            .toList()
            .firstOrNull;
        vehiculeId ??= vehicules
            .where((v) => v.id == data['vehicule_id'])
            .map((v) => v.id)
            .toList()
            .firstOrNull;

        int? conducteurId;
        if (email.isNotEmpty) {
          conducteurId = conducteurs
              .where((c) => c.email.trim().toLowerCase() == email)
              .map((c) => c.id)
              .toList()
              .firstOrNull;
        }
        conducteurId ??= conducteurs
            .where((c) => c.id == data['conducteur_id'])
            .map((c) => c.id)
            .toList()
            .firstOrNull;

        if (vehiculeId == null || conducteurId == null) {
          compteur.ajouterEchec('Affectation distante sans référence locale.');
          continue;
        }

        final dateDebut = (data['date_debut'] ?? '') as String;
        final dateFin = data['date_fin'] as String?;
        final existantes = await db.query(
          'affectations',
          where: 'vehicule_id = ? AND conducteur_id = ? AND date_debut = ?',
          whereArgs: [vehiculeId, conducteurId, dateDebut],
          limit: 1,
        );
        if (existantes.isEmpty) {
          await db.insert('affectations', {
            'vehicule_id': vehiculeId,
            'conducteur_id': conducteurId,
            'date_debut': dateDebut,
            'date_fin': dateFin,
          });
          compteur.recuperes++;
        } else if (dateFin != null && existantes.first['date_fin'] == null) {
          await db.update(
            'affectations',
            {'date_fin': dateFin},
            where: 'id = ?',
            whereArgs: [existantes.first['id']],
          );
          compteur.recuperes++;
        }
        if (dateFin == null) {
          await db.update(
            'vehicules',
            {'conducteur_id': conducteurId},
            where: 'id = ?',
            whereArgs: [vehiculeId],
          );
        }
      } catch (_) {
        compteur.ajouterEchec('Affectation distante illisible.');
      }
    }
  }

  Future<void> _recupererBons(
    _CompteurSync compteur,
    Utilisateur profil,
  ) async {
    final estGestionnaire = profil.role == Constantes.roleGestionnaire;
    Query<Map<String, dynamic>> requete = _firestore.collection(
      Constantes.collectionBons,
    );
    if (!estGestionnaire) {
      requete = requete.where(
        'conducteur_email',
        isEqualTo: profil.email.trim().toLowerCase(),
      );
    }
    final snapshot = await requete.get();
    if (snapshot.docs.isEmpty) return;

    final stations = await _stationDao.lister();
    final conducteurs = await _conducteurDao.lister();
    final vehicules = await _vehiculeDao.lister();
    Query<Map<String, dynamic>> requeteImages = _firestore.collection(
      Constantes.collectionBonsImages,
    );
    if (!estGestionnaire) {
      requeteImages = requeteImages.where(
        'conducteur_email',
        isEqualTo: profil.email.trim().toLowerCase(),
      );
    }
    final imagesSnapshot = await requeteImages.get();
    final imagesParBon = {
      for (final doc in imagesSnapshot.docs) doc.id: doc.data(),
    };

    for (final doc in snapshot.docs) {
      try {
        final data = doc.data();
        final numeroBon = ((data['numero_bon'] ?? doc.id) as String)
            .trim()
            .toUpperCase();

        int? stationId;
        final codeStation = (data['station_code'] ?? '') as String;
        if (codeStation.isNotEmpty) {
          stationId = stations
              .where((s) => _codeStation(s) == codeStation)
              .map((s) => s.id)
              .toList()
              .firstOrNull;
        }
        stationId ??= stations
            .where((s) => s.id == data['station_id'])
            .map((s) => s.id)
            .toList()
            .firstOrNull;
        if (stationId == null) {
          compteur.ajouterEchec('Bon $numeroBon : station locale introuvable.');
          continue;
        }

        int? conducteurId;
        final email = ((data['conducteur_email'] ?? '') as String)
            .trim()
            .toLowerCase();
        if (email.isNotEmpty) {
          conducteurId = conducteurs
              .where((c) => c.email.trim().toLowerCase() == email)
              .map((c) => c.id)
              .toList()
              .firstOrNull;
        }
        conducteurId ??= conducteurs
            .where((c) => c.id == data['conducteur_id'])
            .map((c) => c.id)
            .toList()
            .firstOrNull;
        if (conducteurId == null) {
          compteur.ajouterEchec(
            'Bon $numeroBon : conducteur local introuvable.',
          );
          continue;
        }

        int? vehiculeId;
        final immat = _normaliserImmat(
          (data['vehicule_immatriculation'] ?? '') as String,
        );
        if (immat.isNotEmpty) {
          vehiculeId = vehicules
              .where((v) => _normaliserImmat(v.immatriculation) == immat)
              .map((v) => v.id)
              .toList()
              .firstOrNull;
        }
        vehiculeId ??= vehicules
            .where((v) => v.id == data['vehicule_id'])
            .map((v) => v.id)
            .toList()
            .firstOrNull;
        if (vehiculeId == null) {
          compteur.ajouterEchec('Bon $numeroBon : véhicule local introuvable.');
          continue;
        }

        final existant = await _bonDao.trouverParNumeroBon(numeroBon);
        // Ne jamais écraser une modification locale en attente d'envoi.
        if (existant != null &&
            (existant.statutSync == Constantes.syncEnAttente ||
                existant.statutSync == Constantes.syncEchec)) {
          continue;
        }

        final bon = BonCarburant(
          id: existant?.id,
          numeroBon: numeroBon,
          dateHeure:
              DateTime.tryParse((data['date_heure'] ?? '') as String) ??
              DateTime.now(),
          vehiculeId: vehiculeId,
          conducteurId: conducteurId,
          stationId: stationId,
          typeCarburant: (data['type_carburant'] ?? '') as String,
          litres: ((data['litres'] as num?) ?? 0).toDouble(),
          prixUnitaire: ((data['prix_unitaire'] as num?) ?? 0).toDouble(),
          montant: ((data['montant'] as num?) ?? 0).toDouble(),
          kilometrage: ((data['kilometrage'] as num?) ?? 0).toDouble(),
          statut: (data['statut'] ?? Constantes.statutCree) as String,
          cheminImage: existant?.cheminImage,
          statutSync: Constantes.syncSynchronise,
        );

        if (existant == null) {
          await _bonDao.inserer(bon);
          compteur.recuperes++;
        } else {
          await _bonDao.modifier(bon);
          if (bon.toSqliteMap().toString() !=
              existant.toSqliteMap().toString()) {
            compteur.recuperes++;
          }
        }

        // Télécharge la photo du ticket si elle n'existe pas encore localement.
        final imageDonnees = imagesParBon[doc.id];
        final cheminActuel = existant?.cheminImage;
        final photoAbsente =
            cheminActuel == null ||
            cheminActuel.isEmpty ||
            !await File(cheminActuel).exists();
        if (photoAbsente && imageDonnees != null) {
          final base64Image = imageDonnees['image_base64'] as String?;
          if (base64Image != null && base64Image.isNotEmpty) {
            final chemin = await _enregistrerImageLocale(
              numeroBon,
              base64Image,
              (imageDonnees['mime'] ?? 'image/jpeg') as String,
            );
            final bonLocal = await _bonDao.trouverParNumeroBon(numeroBon);
            if (bonLocal != null && bonLocal.id != null) {
              await _bonDao.modifier(
                bonLocal.copyWith(
                  cheminImage: chemin,
                  statutSync: Constantes.syncSynchronise,
                ),
              );
            }
          }
        }
      } catch (_) {
        compteur.ajouterEchec('Bon distant illisible.');
      }
    }
  }

  Future<String> _enregistrerImageLocale(
    String numeroBon,
    String base64Image,
    String mime,
  ) async {
    final dossierDocuments = await getApplicationDocumentsDirectory();
    final dossierImages = Directory(
      p.join(dossierDocuments.path, 'bons_images'),
    );
    if (!await dossierImages.exists()) {
      await dossierImages.create(recursive: true);
    }
    final extension = mime.contains('png') ? '.png' : '.jpg';
    final nomFichier = '${_slug(numeroBon)}$extension';
    final chemin = p.join(dossierImages.path, nomFichier);
    await File(chemin).writeAsBytes(base64Decode(base64Image));
    return chemin;
  }

  // ---------------------------------------------------------------------
  // Identifiants fixes et normalisation
  // ---------------------------------------------------------------------

  static String _codeStation(Station station) =>
      'station_${_slug(station.nom)}';

  static String _idConducteur(Conducteur conducteur) {
    final email = conducteur.email.trim().toLowerCase();
    if (email.isNotEmpty) return email;
    return 'conducteur_${conducteur.id ?? _slug(conducteur.nomComplet)}';
  }

  static String _idVehicule(Vehicule vehicule) =>
      _normaliserImmat(vehicule.immatriculation).replaceAll('-', '_');

  static String _idAffectation(
    Affectation affectation,
    Vehicule vehicule,
    Conducteur conducteur,
  ) =>
      'aff_${_idVehicule(vehicule)}_${_slug(_idConducteur(conducteur))}'
      '_${affectation.dateDebut.millisecondsSinceEpoch}';

  static String _idBon(BonCarburant bon) => bon.numeroBon.trim().toUpperCase();

  static String _normaliserImmat(String valeur) =>
      valeur.trim().toUpperCase().replaceAll(' ', '');

  static String _mimeDepuisChemin(String chemin) {
    final extension = p.extension(chemin).toLowerCase();
    if (extension == '.png') return 'image/png';
    if (extension == '.webp') return 'image/webp';
    return 'image/jpeg';
  }

  static String _slug(String valeur) {
    final buffer = StringBuffer();
    var dernierTiret = false;
    for (final rune in valeur.toLowerCase().runes) {
      final caractere = String.fromCharCode(rune);
      final alphabet = RegExp(r'[a-z0-9]');
      if (alphabet.hasMatch(caractere)) {
        buffer.write(caractere);
        dernierTiret = false;
      } else if (caractere == 'à' || caractere == 'â' || caractere == 'ä') {
        buffer.write('a');
        dernierTiret = false;
      } else if (caractere == 'é' || caractere == 'è' || caractere == 'ê') {
        buffer.write('e');
        dernierTiret = false;
      } else if (caractere == 'î' || caractere == 'ï') {
        buffer.write('i');
        dernierTiret = false;
      } else if (caractere == 'ô' || caractere == 'ö') {
        buffer.write('o');
        dernierTiret = false;
      } else if (caractere == 'ù' || caractere == 'û' || caractere == 'ü') {
        buffer.write('u');
        dernierTiret = false;
      } else if (caractere == 'ç') {
        buffer.write('c');
        dernierTiret = false;
      } else if (!dernierTiret && buffer.isNotEmpty) {
        buffer.write('_');
        dernierTiret = true;
      }
    }
    var resultat = buffer.toString();
    while (resultat.endsWith('_')) {
      resultat = resultat.substring(0, resultat.length - 1);
    }
    return resultat.isEmpty ? 'inconnu' : resultat;
  }
}

extension _PremierOuNull<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
