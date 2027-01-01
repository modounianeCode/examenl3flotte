# Flotte & Carburant

Application mobile Flutter de gestion d'une flotte de véhicules et des bons de carburant.

Projet réalisé dans le cadre de l'examen de Licence 3 — Développement Mobile (Université IBA Der Thiam de Thiès), année universitaire 2026-2027.

L'application permet de gérer les utilisateurs, les stations-service, les conducteurs, les véhicules, les affectations et les pleins de carburant. Elle prend également en charge la lecture de tickets par OCR, la vérification des données, l'enregistrement hors ligne dans SQLite et la synchronisation avec Firebase.

## Fonctionnalités

### Authentification et rôles

- Inscription avec nom, prénom, adresse, téléphone, e-mail, mot de passe et rôle.
- Connexion par Firebase Authentication.
- Conservation de la session après redémarrage.
- Déconnexion et écrans privés protégés.
- Gestion des erreurs d'identifiants, de validation et de réseau.
- Rôles disponibles :
  - Gestionnaire : accès à la flotte, aux conducteurs, aux stations, au tableau de bord et à la validation des bons.
  - Conducteur : consultation et saisie de ses propres bons.
- Profil utilisateur mis en cache dans SQLite comme repli hors ligne.

### Stations-service

- Chargement automatique de cinq stations fictives au premier lancement.
- Consultation de la liste des stations.
- Ajout, modification et désactivation pour le gestionnaire.
- Associations de chaque bon à une station.
- Appel du contact ou ouverture de l'itinéraire dans une application de cartes.

### Véhicules et conducteurs

- CRUD des véhicules : immatriculation, marque/modèle, type, carburant, capacité du réservoir, kilométrage et état.
- États pris en charge : actif, immobilisé, maintenance.
- CRUD des conducteurs : nom, prénom, téléphone, e-mail et numéro de permis.
- Appel téléphonique et envoi d'e-mail depuis la fiche conducteur (`url_launcher`).
- Affectation d'un conducteur à un véhicule avec historique des affectations.
- Recherche de véhicules et de conducteurs.
- Page de détails d'un véhicule avec historique de ses pleins.

### Scanner et bons de carburant

- Capture d'un ticket avec la caméra ou sélection depuis la galerie.
- Aperçu de l'image avant traitement.
- Reconnaissance du texte avec Google ML Kit.
- Pré-remplissage d'un formulaire de vérification.
- Saisie manuelle disponible lorsque l'OCR échoue.
- Sauvegarde durable de l'image dans le dossier de documents de l'application.
- Contrôles métier :
  - montant cohérent avec litres × prix unitaire ;
  - litres inférieurs ou égaux à la capacité du réservoir ;
  - kilométrage strictement supérieur au kilométrage précédent ;
  - carburant compatible avec celui du véhicule ;
  - absence de doublon sur le numéro de bon ou sur les données principales.
- Statuts : créé, en attente de validation, validé ou rejeté.
- Validation et rejet des bons par le gestionnaire.

### Liste, filtres et tableau de bord

- Recherche et filtres par date, véhicule, conducteur, station, statut et état de synchronisation.
- Consultation détaillée d'un bon avec photo du ticket.
- Modification et suppression des bons selon les permissions.
- Tableau de bord avec :
  - nombre de véhicules et nombre de véhicules actifs ;
  - nombre de conducteurs ;
  - nombre de pleins par statut ;
  - total des litres ;
  - dépenses du mois ;
  - consommation moyenne par véhicule en L/100 km ;
  - état de synchronisation des bons.

## Architecture technique

```text
lib/
├── database/       DAO SQLite et configuration de la base
├── models/         Modèles métier et conversions SQLite/Firestore
├── screens/        Écrans Flutter organisés par fonctionnalité
├── services/       Authentification, OCR, contrôles et synchronisation
├── utils/          Constantes, formats, thème et données initiales
└── widgets/        Composants réutilisables
```

- Framework : Flutter / Dart
- Plateforme principale : Android
- Base locale : SQLite avec `sqflite`
- Service distant : Firebase Authentication et Cloud Firestore
- OCR : Google ML Kit Text Recognition
- Caméra et galerie : `image_picker`
- Détection réseau : `connectivity_plus`
- Liens externes (appel, e-mail, itinéraire) : `url_launcher`
- Formatage localisé : `intl`

## Base SQLite

Le fichier est conservé sous le nom `flotte_carburant.db`. Les clés étrangères sont activées à l'ouverture.

| Table | Rôle |
|---|---|
| `users` | Profils locaux liés aux comptes Firebase |
| `stations` | Stations-service |
| `conducteurs` | Fiches des conducteurs |
| `vehicules` | Véhicules et affectation courante |
| `affectations` | Historique conducteur/véhicule |
| `bons_carburant` | Pleins, photo, statut métier et statut de synchronisation |

Principales relations :

- un véhicule peut être lié à un conducteur ;
- une affectation relie un véhicule à un conducteur ;
- un bon référence un véhicule, un conducteur et une station ;
- le nombre de bons est limité par l'unicité du `numero_bon`.

Les écrans lisent les données via les DAO, de sorte que SQLite reste la source locale persistante même hors connexion.

## Synchronisation

Le fonctionnement est hybride :

1. Les opérations locales sont enregistrées dans SQLite.
2. Un statut de synchronisation indique `en_attente`, `synchronise` ou `echec`.
3. Lorsqu'une connexion est détectée, les données locales sont envoyées à Firestore.
4. Les données distantes autorisées sont récupérées puis intégrées localement.
5. Un retour réseau déclenche automatiquement une nouvelle synchronisation.

Dans les limites des règles Firestore, le gestionnaire peut synchroniser le référentiel complet, tandis qu'un conducteur est restreint à ses propres bons.

## Configuration Firebase

Le projet Android contient déjà les fichiers suivants :

- `android/app/google-services.json`
- `lib/firebase_options.dart`
- `firebase.json`
- `firestore.rules`

Pour créer ou reconnecter un autre projet Firebase :

1. Installer Firebase CLI et FlutterFire CLI :

```bash
npm install -g firebase-tools
dart pub global activate flutterfire_cli
```

2. Se connecter puis sélectionner/créer le projet :

```bash
firebase login
flutterfire configure --project=<ID_DU_PROJET>
```

3. Activer dans Firebase Console :
   - Authentication > Sign-in method > E-mail/mot de passe ;
   - Cloud Firestore en mode basé sur les règles du projet.

4. Déployer les règles de sécurité :

```bash
firebase deploy --only firestore:rules
```

Firebase doit être configuré avant le lancement pour Android. Sans configuration valide, l'initialisation Firebase échoue au démarrage.

## Stations chargées au premier lancement

| Station | Ville | Adresse |
|---|---|---|
| Station Oasis Thiès | Thiès | Route de Dakar |
| Station Horizon Mbour | Mbour | Avenue Caroline Faye |
| Station Teranga Rufisque | Rufisque | Route de Bargny |
| Station Sahel Diamniadio | Diamniadio | Sortie Pôle urbain |
| Station Baobab Kaolack | Kaolack | Route de Kaolack Centre |

## Tickets de test

Trois tickets sont disponibles dans `assets/tickets/` :

| Ticket | Station | Bon | Plaque | Litres | Montant |
|---|---|---|---|---:|---:|
| `ticket_carburant_1.png` | Station Oasis Thiès | BC-2026-0142 | DK-4521-AB | 85,00 L | 64 175 FCFA |
| `ticket_carburant_2.png` | Station Horizon Mbour | BC-2026-0157 | DK-7712-EF | 120,00 L | 90 600 FCFA |
| `ticket_carburant_3.png` | Station Teranga Rufisque | BC-2026-0163 | DK-8830-CD | 42,30 L | 41 877 FCFA |

Les données OCR doivent toujours être vérifiées manuellement avant l'enregistrement.

## Logo et identité visuelle

Le visuel source fourni se trouve dans `assets/logo/logo.jpeg`. À partir de ce fichier, l'application embarque :

- `assets/logo/logo.png` : logo complet (emblème + nom FlotteCarburant) sur fond transparent, affiché sur l'écran de connexion ;
- `assets/logo/logo_emblem.png` : emblème seul sur fond transparent ;
- les icônes de lancement Android dans `android/app/src/main/res/mipmap-*` (adaptatives et héritées) ;
- l'écran de démarrage Android (`launch_background.xml`, `values-v31/styles.xml`, `drawable-nodpi/launch_image.png`).

La palette du logo s'accorde avec le thème « carnet de bord » de l'application.

## Autorisations Android

Le fichier `android/app/src/main/AndroidManifest.xml` déclare :

- `android.permission.CAMERA`
- `android.permission.READ_MEDIA_IMAGES`
- `READ_EXTERNAL_STORAGE`, limité aux appareils Android 32 ou inférieur

Le téléphone demande les autorisations au moment de l'accès. Si l'autorisation est refusée, l'écran affiche un message explicite et propose une nouvelle tentative.

## Prérequis

- Flutter SDK avec Dart 3.14 ou supérieur.
- Android SDK.
- Android Studio ou VS Code.
- Un appareil ou émulateur Android.
- Une connexion Internet pour Firebase et la synchronisation.
- Un projet Firebase configuré pour Android.

## Installation et lancement

Depuis la racine du projet :

```bash
flutter pub get
flutter doctor
flutter run
```

Pour cibler un appareil Android précis :

```bash
flutter devices
flutter run -d <ID_APPAREIL>
```

L'application utilise plusieurs fichiers générés par FlutterFire et Android. Si la configuration Firebase est remplacée, lancer `flutterfire configure` puis vérifier `lib/firebase_options.dart` et `android/app/google-services.json`.

## Tests

Exécuter l'ensemble des tests unitaires et widgets :

```bash
flutter test
```

Les tests actuels couvrent notamment :

- l'extraction OCR des trois tickets fournis ;
- la tolérance aux virgules, aux accents et aux libellés alternatifs ;
- la cohérence du montant ;
- la capacité du réservoir ;
- la progression du kilométrage ;
- les champs obligatoires ;
- les carburants incompatibles ;
- les doublons ;
- les composants Flutter simples.

## Génération de l'APK

Construire une APK installable :

```bash
flutter build apk --split-per-abi
```

Les fichiers sont produits dans `build/app/outputs/flutter-apk/`.

Pour générer l'APK release signé (configuration lue depuis `android/key.properties`, non versionné) :

```bash
flutter build apk --release
```

Le keystore local `android/app/upload-keystore.jks` et `android/key.properties` sont ignorés par Git. Sur une autre machine, créer son propre keystore et renseigner :

```properties
storePassword=<mot_de_passe>
keyPassword=<mot_de_passe>
keyAlias=flotte
storeFile=upload-keystore.jks
```

L'APK release est ensuite disponible dans `build/app/outputs/flutter-apk/app-release.apk`. Les règles R8 de `android/app/proguard-rules.pro` évitent les avertissements liés aux reconnaisseurs ML Kit optionnels non embarqués.

## Qualité et vérification

Avant de remettre le projet :

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

## Documentation technique

Le document technique complet est disponible à la racine du projet :

- `Document_Technique_Flotte_Carburant.pdf` (15 pages) : choix technologiques, architecture, schéma SQLite, Firebase et règles, fonctionnalités, logo, captures d’écran, tickets OCR, tests, installation et signature de l’APK.
- `docs/document_technique.html` : source HTML du document.
- `docs/captures/` : captures d’écran utilisées dans le rapport.

## Livrables remis

- code source accessible depuis GitHub (`modounianeCode/examenl3flotte`, branche `modou`) ;
- README explicatif ;
- APK Android signé : `build/app/outputs/flutter-apk/app-release.apk` ;
- document technique PDF : `Document_Technique_Flotte_Carburant.pdf`.

## Licence

Projet académique développé dans le cadre de l'examen de Licence 3. Les tickets et stations présents dans les ressources sont des données fictives destinées aux tests.
