/// Constantes globales de l'application (rôles, collections, statuts).
class Constantes {
  Constantes._();

  static const String appNom = 'Flotte & Carburant';

  // Collections Firestore
  static const String collectionUsers = 'users';
  static const String collectionStations = 'stations';
  static const String collectionConducteurs = 'conducteurs';
  static const String collectionVehicules = 'vehicules';
  static const String collectionAffectations = 'affectations';
  static const String collectionBons = 'bons';
  static const String collectionBonsImages = 'bons_images';

  // Rôles
  static const String roleGestionnaire = 'gestionnaire';
  static const String roleConducteur = 'conducteur';
  static const List<String> roles = [roleGestionnaire, roleConducteur];

  static String libelleRole(String role) {
    switch (role) {
      case roleGestionnaire:
        return 'Gestionnaire';
      case roleConducteur:
        return 'Conducteur';
      default:
        return role;
    }
  }

  // Types de véhicules
  static const String typeVoiture = 'voiture';
  static const String typeCamionnette = 'camionnette';
  static const String typeCamion = 'camion';
  static const List<String> typesVehicule = [
    typeVoiture,
    typeCamionnette,
    typeCamion,
  ];

  static String libelleTypeVehicule(String type) {
    switch (type) {
      case typeVoiture:
        return 'Voiture';
      case typeCamionnette:
        return 'Camionnette';
      case typeCamion:
        return 'Camion';
      default:
        return type;
    }
  }

  // États des véhicules
  static const String etatActif = 'actif';
  static const String etatImmobilise = 'immobilise';
  static const String etatMaintenance = 'maintenance';
  static const List<String> etatsVehicule = [
    etatActif,
    etatImmobilise,
    etatMaintenance,
  ];

  static String libelleEtatVehicule(String etat) {
    switch (etat) {
      case etatActif:
        return 'Actif';
      case etatImmobilise:
        return 'Immobilisé';
      case etatMaintenance:
        return 'En maintenance';
      default:
        return etat;
    }
  }

  // Carburants
  static const String carburantGasoil = 'gasoil';
  static const String carburantSuper = 'super';
  static const List<String> carburants = [carburantGasoil, carburantSuper];

  static String libelleCarburant(String carburant) {
    switch (carburant) {
      case carburantGasoil:
        return 'Gasoil';
      case carburantSuper:
        return 'Super sans plomb';
      default:
        return carburant;
    }
  }

  // Statuts de synchronisation
  static const String syncEnAttente = 'en_attente';
  static const String syncSynchronise = 'synchronise';
  static const String syncEchec = 'echec';

  static String libelleSync(String statut) {
    switch (statut) {
      case syncEnAttente:
        return 'En attente de synchronisation';
      case syncSynchronise:
        return 'Synchronisé';
      case syncEchec:
        return 'Échec de synchronisation';
      default:
        return statut;
    }
  }

  // Statuts des bons de carburant
  static const String statutCree = 'cree';
  static const String statutEnAttente = 'en_attente';
  static const String statutValide = 'valide';
  static const String statutRejete = 'rejete';

  static const List<String> statuts = [
    statutCree,
    statutEnAttente,
    statutValide,
    statutRejete,
  ];

  static String libelleStatut(String statut) {
    switch (statut) {
      case statutCree:
        return 'Créé';
      case statutEnAttente:
        return 'En attente de validation';
      case statutValide:
        return 'Validé';
      case statutRejete:
        return 'Rejeté';
      default:
        return statut;
    }
  }
}
