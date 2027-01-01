import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../database/conducteur_dao.dart';
import '../database/utilisateur_dao.dart';
import '../models/conducteur.dart';
import '../models/utilisateur.dart';
import '../utils/constantes.dart';

/// Service d'authentification : Firebase Auth (compte) + Firestore (profil
/// partagé dans `users/{uid}`) + cache SQLite (profil hors ligne).
/// Aucun mot de passe n'est stocké localement ni dans Firestore.
class AuthService {
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    UtilisateurDao? dao,
    ConducteurDao? conducteurDao,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _dao = dao ?? UtilisateurDao(),
       _conducteurDao = conducteurDao ?? ConducteurDao();

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final UtilisateurDao _dao;
  final ConducteurDao _conducteurDao;

  /// Opération d'inscription ou de connexion en cours. L'écoute
  /// `authStateChanges` peut se déclencher avant que le profil Firestore et
  /// SQLite ne soient enregistrés : on attend la fin de l'opération pour
  /// éviter de créer un profil par défaut en parallèle.
  Completer<void>? _operationAuthEnCours;

  Future<T> _executerOperationAuth<T>(Future<T> Function() action) async {
    while (_operationAuthEnCours != null) {
      await _operationAuthEnCours!.future;
    }
    final completer = Completer<void>();
    _operationAuthEnCours = completer;
    try {
      return await action();
    } finally {
      if (identical(_operationAuthEnCours, completer)) {
        _operationAuthEnCours = null;
      }
      if (!completer.isCompleted) completer.complete();
    }
  }

  Future<void> _attendreOperationAuth() async {
    while (_operationAuthEnCours != null) {
      await _operationAuthEnCours!.future;
    }
  }

  /// Flux d'état de connexion : pilote l'AuthGate et la session conservée.
  Stream<User?> get changementsAuth => _auth.authStateChanges();

  User? get utilisateurFirebase => _auth.currentUser;

  bool get estConnecte => _auth.currentUser != null;

  /// Inscription : crée le compte Firebase Auth puis le profil `users/{uid}`.
  Future<Utilisateur> inscrire({
    required String nom,
    required String prenom,
    required String adresse,
    required String telephone,
    required String email,
    required String motDePasse,
    required String role,
  }) {
    return _executerOperationAuth(() async {
      final emailNettoye = email.trim().toLowerCase();
      final roleChoisi = Constantes.roles.contains(role)
          ? role
          : Constantes.roleConducteur;

      final credential = await _auth.createUserWithEmailAndPassword(
        email: emailNettoye,
        password: motDePasse,
      );
      final user = credential.user!;

      try {
        final nomComplet = '$prenom $nom'.trim();
        if (nomComplet.isNotEmpty) {
          await user.updateDisplayName(nomComplet);
        }

        final utilisateur = Utilisateur(
          uidDistant: user.uid,
          nom: nom.trim(),
          prenom: prenom.trim(),
          adresse: adresse.trim(),
          telephone: telephone.trim(),
          email: (user.email ?? emailNettoye).trim().toLowerCase(),
          role: roleChoisi,
        );

        await _firestore
            .collection(Constantes.collectionUsers)
            .doc(user.uid)
            .set({
              ...utilisateur.toFirestoreMap(),
              'createdAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            });

        await _dao.enregistrer(utilisateur);
        await _assurerFicheConducteur(utilisateur);
        return utilisateur;
      } catch (_) {
        // Évite un compte Auth sans profil Firestore/exploitable.
        try {
          await _dao.supprimerParUid(user.uid);
        } catch (_) {
          // Nettoie au mieux le cache local.
        }
        try {
          await user.delete();
        } catch (_) {
          await _auth.signOut();
        }
        rethrow;
      }
    });
  }

  /// Connexion : authentifie puis charge le profil (distant, repli local).
  Future<Utilisateur> connecter(String email, String motDePasse) {
    return _executerOperationAuth(() async {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: motDePasse,
      );
      final user = credential.user!;
      return _chargerProfil(user);
    });
  }

  /// Déconnexion : ferme la session Firebase et purge le cache local.
  Future<void> deconnecter() async {
    final uid = _auth.currentUser?.uid;
    await _auth.signOut();
    if (uid != null) {
      await _dao.supprimerParUid(uid);
    }
  }

  /// Profil de l'utilisateur connecté, pour restaurer la session au démarrage.
  Future<Utilisateur?> utilisateurCourant() async {
    await _attendreOperationAuth();
    final user = _auth.currentUser;
    if (user == null) return null;

    // Le cache local répond immédiatement, même hors connexion.
    final local = await _dao.trouverParUid(user.uid);
    if (local != null) {
      await _assurerFicheConducteur(local);
      return local;
    }

    return _chargerProfil(user);
  }

  Future<Utilisateur> _chargerProfil(User user) async {
    try {
      final doc = await _firestore
          .collection(Constantes.collectionUsers)
          .doc(user.uid)
          .get();

      Utilisateur profil;
      if (doc.exists) {
        profil = Utilisateur.fromFirestoreMap(user.uid, doc.data() ?? {});
      } else {
        // Compte Auth créé hors application : on crée un profil minimal.
        final morceaux = (user.displayName ?? '').trim().split(' ');
        profil = Utilisateur(
          uidDistant: user.uid,
          nom: morceaux.length > 1 ? morceaux.sublist(1).join(' ') : '',
          prenom: morceaux.isNotEmpty ? morceaux.first : '',
          adresse: '',
          telephone: '',
          email: (user.email ?? '').toLowerCase(),
          role: Constantes.roleConducteur,
        );
        await _firestore
            .collection(Constantes.collectionUsers)
            .doc(user.uid)
            .set({
              ...profil.toFirestoreMap(),
              'createdAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            });
      }

      await _dao.enregistrer(profil);
      await _assurerFicheConducteur(profil);
      return profil;
    } catch (_) {
      // Hors connexion ou service distant indisponible : repli SQLite.
      final local = await _dao.trouverParUid(user.uid);
      if (local != null) return local;
      rethrow;
    }
  }

  /// Un compte Conducteur dispose automatiquement de sa fiche dans
  /// `conducteurs` : elle apparaît dans la liste des conducteurs et sur le
  /// tableau de bord du gestionnaire, et permet au conducteur d'enregistrer
  /// ses propres bons sans choisir son nom.
  Future<void> _assurerFicheConducteur(Utilisateur utilisateur) async {
    if (utilisateur.role != Constantes.roleConducteur) return;
    final email = utilisateur.email.trim().toLowerCase();
    if (email.isEmpty) return;
    final existante = await _conducteurDao.trouverParEmail(email);
    if (existante != null) {
      // Complète une fiche locale vide laissée par une ancienne tentative
      // d'inscription interrompue, sans écraser une fiche déjà renseignée.
      if (existante.nom.trim().isEmpty &&
          existante.prenom.trim().isEmpty &&
          (utilisateur.nom.trim().isNotEmpty ||
              utilisateur.prenom.trim().isNotEmpty)) {
        await _conducteurDao.modifier(
          existante.copyWith(
            nom: utilisateur.nom.trim(),
            prenom: utilisateur.prenom.trim(),
            telephone: utilisateur.telephone.trim(),
          ),
        );
      }
      return;
    }

    await _conducteurDao.inserer(
      Conducteur(
        nom: utilisateur.nom.trim(),
        prenom: utilisateur.prenom.trim(),
        telephone: utilisateur.telephone.trim(),
        email: email,
      ),
    );
  }

  /// Traduit les erreurs Firebase en messages français compréhensibles.
  static String traduireErreur(Object erreur) {
    if (erreur is FirebaseAuthException) {
      switch (erreur.code) {
        case 'email-already-in-use':
          return 'Un compte existe déjà avec cette adresse e-mail.';
        case 'invalid-email':
          return 'Adresse e-mail invalide.';
        case 'weak-password':
          return 'Le mot de passe doit contenir au moins 6 caractères.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
        case 'invalid-login-credentials':
          return 'E-mail ou mot de passe incorrect.';
        case 'user-disabled':
          return 'Ce compte a été désactivé.';
        case 'too-many-requests':
          return 'Trop de tentatives. Réessayez dans quelques minutes.';
        case 'network-request-failed':
          return 'Absence de connexion. Vérifiez votre réseau puis réessayez.';
        case 'operation-not-allowed':
          return 'La connexion par e-mail n\'est pas activée pour ce projet.';
        case 'missing-email':
          return 'Veuillez saisir votre adresse e-mail.';
        default:
          return 'Erreur d\'authentification : ${erreur.message ?? erreur.code}';
      }
    }

    if (erreur is FirebaseException) {
      switch (erreur.code) {
        case 'unavailable':
        case 'network-request-failed':
        case 'deadline-exceeded':
          return 'Service distant indisponible. Vérifiez votre connexion.';
        case 'permission-denied':
          return 'Action non autorisée par les règles de sécurité.';
        default:
          return 'Erreur du service distant : ${erreur.message ?? erreur.code}';
      }
    }

    return 'Une erreur inattendue s\'est produite. Réessayez.';
  }
}
