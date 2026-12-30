import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../utils/stations_initiales.dart';

/// Point d'accès unique à la base SQLite locale.
class DbHelper {
  DbHelper._();

  static final DbHelper instance = DbHelper._();
  static const String nomBase = 'flotte_carburant.db';
  static const int versionBase = 2;

  Database? _database;

  Future<Database> get database async {
    final existante = _database;
    if (existante != null && existante.isOpen) return existante;
    _database = await _ouvrir();
    return _database!;
  }

  Future<Database> _ouvrir() async {
    final chemin = p.join(await getDatabasesPath(), nomBase);
    return openDatabase(
      chemin,
      version: versionBase,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await _creerTables(db);
    await _chargerStationsInitiales(db);
  }

  Future<void> _onUpgrade(Database db, int ancienneVersion, int nouvelleVersion) async {
    if (ancienneVersion < 2) {
      await _creerTables(db);
      await _chargerStationsInitiales(db);
    }
  }

  Future<void> _creerTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uid_distant TEXT NOT NULL UNIQUE,
        nom TEXT NOT NULL,
        prenom TEXT NOT NULL,
        adresse TEXT NOT NULL DEFAULT '',
        telephone TEXT NOT NULL DEFAULT '',
        email TEXT NOT NULL UNIQUE,
        role TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS stations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nom TEXT NOT NULL,
        ville TEXT NOT NULL,
        adresse TEXT NOT NULL,
        contact TEXT NOT NULL DEFAULT '',
        actif INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS conducteurs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nom TEXT NOT NULL,
        prenom TEXT NOT NULL,
        telephone TEXT NOT NULL DEFAULT '',
        email TEXT NOT NULL DEFAULT '',
        numero_permis TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS vehicules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        immatriculation TEXT NOT NULL UNIQUE,
        marque_modele TEXT NOT NULL,
        type TEXT NOT NULL,
        carburant TEXT NOT NULL,
        capacite_reservoir REAL NOT NULL,
        kilometrage REAL NOT NULL DEFAULT 0,
        etat TEXT NOT NULL DEFAULT 'actif',
        conducteur_id INTEGER,
        FOREIGN KEY (conducteur_id) REFERENCES conducteurs (id)
          ON UPDATE CASCADE ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS affectations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vehicule_id INTEGER NOT NULL,
        conducteur_id INTEGER NOT NULL,
        date_debut TEXT NOT NULL,
        date_fin TEXT,
        FOREIGN KEY (vehicule_id) REFERENCES vehicules (id)
          ON UPDATE CASCADE ON DELETE CASCADE,
        FOREIGN KEY (conducteur_id) REFERENCES conducteurs (id)
          ON UPDATE CASCADE ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS bons_carburant (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        numero_bon TEXT NOT NULL UNIQUE,
        date_heure TEXT NOT NULL,
        vehicule_id INTEGER NOT NULL,
        conducteur_id INTEGER NOT NULL,
        station_id INTEGER NOT NULL,
        type_carburant TEXT NOT NULL,
        litres REAL NOT NULL,
        prix_unitaire REAL NOT NULL,
        montant REAL NOT NULL,
        kilometrage REAL NOT NULL,
        statut TEXT NOT NULL DEFAULT 'cree',
        chemin_image TEXT,
        statut_sync TEXT NOT NULL DEFAULT 'en_attente',
        FOREIGN KEY (vehicule_id) REFERENCES vehicules (id)
          ON UPDATE CASCADE ON DELETE RESTRICT,
        FOREIGN KEY (conducteur_id) REFERENCES conducteurs (id)
          ON UPDATE CASCADE ON DELETE RESTRICT,
        FOREIGN KEY (station_id) REFERENCES stations (id)
          ON UPDATE CASCADE ON DELETE RESTRICT
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_bons_date ON bons_carburant (date_heure)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_bons_vehicule ON bons_carburant (vehicule_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_bons_conducteur ON bons_carburant (conducteur_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_affectations_vehicule ON affectations (vehicule_id)',
    );
  }

  /// Insère les 5 stations fictives si la table `stations` est vide.
  Future<void> _chargerStationsInitiales(Database db) async {
    final resultat = await db.rawQuery('SELECT COUNT(*) AS total FROM stations');
    final total = (resultat.first['total'] as int?) ?? 0;
    if (total > 0) return;

    final batch = db.batch();
    for (final station in stationsInitiales) {
      batch.insert(
        'stations',
        station.toSqliteMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> fermer() async {
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
    }
    _database = null;
  }
}
