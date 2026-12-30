import 'package:sqflite/sqflite.dart';

import '../models/affectation.dart';
import '../models/conducteur.dart';
import 'db_helper.dart';

/// Opérations CRUD sur `conducteurs` et gestion des `affectations`.
class ConducteurDao {
  ConducteurDao({DbHelper? dbHelper}) : _dbHelper = dbHelper ?? DbHelper.instance;

  final DbHelper _dbHelper;
  static const String table = 'conducteurs';

  Future<int> inserer(Conducteur conducteur) async {
    final db = await _dbHelper.database;
    return db.insert(
      table,
      conducteur.toSqliteMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<int> modifier(Conducteur conducteur) async {
    if (conducteur.id == null) {
      throw ArgumentError('Le conducteur à modifier doit avoir un id.');
    }
    final db = await _dbHelper.database;
    return db.update(
      table,
      conducteur.toSqliteMap(),
      where: 'id = ?',
      whereArgs: [conducteur.id],
    );
  }

  Future<int> supprimer(int id) async {
    final db = await _dbHelper.database;
    return db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  Future<Conducteur?> trouverParId(int id) async {
    final db = await _dbHelper.database;
    final lignes = await db.query(
      table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (lignes.isEmpty) return null;
    return Conducteur.fromSqliteMap(lignes.first);
  }

  /// Recherche un conducteur par e-mail (insensible à la casse), utilisé pour
  /// rattacher un compte Conducteur à sa fiche et filtrer ses propres bons.
  Future<Conducteur?> trouverParEmail(String email) async {
    final emailNettoye = email.trim().toLowerCase();
    if (emailNettoye.isEmpty) return null;
    final db = await _dbHelper.database;
    final lignes = await db.query(
      table,
      where: 'LOWER(email) = ?',
      whereArgs: [emailNettoye],
      limit: 1,
    );
    if (lignes.isEmpty) return null;
    return Conducteur.fromSqliteMap(lignes.first);
  }

  Future<List<Conducteur>> lister() async {
    final db = await _dbHelper.database;
    final lignes = await db.query(table, orderBy: 'nom ASC, prenom ASC');
    return lignes.map(Conducteur.fromSqliteMap).toList();
  }

  Future<List<Conducteur>> rechercher(String terme) async {
    final db = await _dbHelper.database;
    final motif = '%${terme.trim()}%';
    final lignes = await db.query(
      table,
      where: 'nom LIKE ? OR prenom LIKE ? OR telephone LIKE ? OR email LIKE ?',
      whereArgs: [motif, motif, motif, motif],
      orderBy: 'nom ASC, prenom ASC',
    );
    return lignes.map(Conducteur.fromSqliteMap).toList();
  }

  Future<int> compter() async {
    final db = await _dbHelper.database;
    final resultat = await db.rawQuery('SELECT COUNT(*) AS total FROM $table');
    return (resultat.first['total'] as int?) ?? 0;
  }

  // ---------------------------------------------------------------------
  // Affectations conducteur <-> véhicule avec historique
  // ---------------------------------------------------------------------

  /// Affecte un conducteur à un véhicule :
  /// - clôture les affectations actives du véhicule et du conducteur ;
  /// - crée une nouvelle affectation ;
  /// - met à jour `vehicules.conducteur_id`.
  Future<int> affecter({
    required int vehiculeId,
    required int conducteurId,
    DateTime? dateDebut,
  }) async {
    final db = await _dbHelper.database;
    final debut = (dateDebut ?? DateTime.now()).toIso8601String();

    return db.transaction((txn) async {
      // Véhicules précédemment affectés à ce conducteur.
      final affectationsConducteur = await txn.query(
        'affectations',
        columns: ['vehicule_id'],
        where: 'conducteur_id = ? AND date_fin IS NULL',
        whereArgs: [conducteurId],
      );
      for (final ligne in affectationsConducteur) {
        final autreVehiculeId = ligne['vehicule_id'] as int;
        if (autreVehiculeId != vehiculeId) {
          await txn.update(
            'vehicules',
            {'conducteur_id': null},
            where: 'id = ?',
            whereArgs: [autreVehiculeId],
          );
        }
      }

      // Clôture des affectations actives concernées.
      await txn.update(
        'affectations',
        {'date_fin': debut},
        where: 'conducteur_id = ? AND date_fin IS NULL',
        whereArgs: [conducteurId],
      );
      await txn.update(
        'affectations',
        {'date_fin': debut},
        where: 'vehicule_id = ? AND date_fin IS NULL',
        whereArgs: [vehiculeId],
      );

      final id = await txn.insert('affectations', {
        'vehicule_id': vehiculeId,
        'conducteur_id': conducteurId,
        'date_debut': debut,
        'date_fin': null,
      });

      await txn.update(
        'vehicules',
        {'conducteur_id': conducteurId},
        where: 'id = ?',
        whereArgs: [vehiculeId],
      );

      return id;
    });
  }

  /// Clôture une affectation et libère le véhicule s'il n'a plus
  /// d'affectation active.
  Future<void> terminerAffectation(int affectationId, {DateTime? dateFin}) async {
    final db = await _dbHelper.database;
    final fin = (dateFin ?? DateTime.now()).toIso8601String();

    await db.transaction((txn) async {
      final lignes = await txn.query(
        'affectations',
        columns: ['vehicule_id'],
        where: 'id = ?',
        whereArgs: [affectationId],
        limit: 1,
      );
      if (lignes.isEmpty) return;
      final vehiculeId = lignes.first['vehicule_id'] as int;

      await txn.update(
        'affectations',
        {'date_fin': fin},
        where: 'id = ? AND date_fin IS NULL',
        whereArgs: [affectationId],
      );

      final actives = await txn.query(
        'affectations',
        columns: ['id'],
        where: 'vehicule_id = ? AND date_fin IS NULL',
        whereArgs: [vehiculeId],
        limit: 1,
      );
      if (actives.isEmpty) {
        await txn.update(
          'vehicules',
          {'conducteur_id': null},
          where: 'id = ?',
          whereArgs: [vehiculeId],
        );
      }
    });
  }

  Future<Affectation?> affectationActiveVehicule(int vehiculeId) async {
    final db = await _dbHelper.database;
    final lignes = await db.query(
      'affectations',
      where: 'vehicule_id = ? AND date_fin IS NULL',
      whereArgs: [vehiculeId],
      orderBy: 'date_debut DESC',
      limit: 1,
    );
    if (lignes.isEmpty) return null;
    return Affectation.fromSqliteMap(lignes.first);
  }

  Future<List<Affectation>> historiqueAffectations({
    int? vehiculeId,
    int? conducteurId,
  }) async {
    final db = await _dbHelper.database;
    final conditions = <String>[];
    final args = <Object?>[];
    if (vehiculeId != null) {
      conditions.add('vehicule_id = ?');
      args.add(vehiculeId);
    }
    if (conducteurId != null) {
      conditions.add('conducteur_id = ?');
      args.add(conducteurId);
    }
    final lignes = await db.query(
      'affectations',
      where: conditions.isEmpty ? null : conditions.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'date_debut DESC',
    );
    return lignes.map(Affectation.fromSqliteMap).toList();
  }
}
