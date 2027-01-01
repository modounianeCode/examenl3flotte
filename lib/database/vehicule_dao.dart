import 'package:sqflite/sqflite.dart';

import '../models/vehicule.dart';
import 'db_helper.dart';

/// Opérations CRUD sur la table locale `vehicules`.
class VehiculeDao {
  VehiculeDao({DbHelper? dbHelper}) : _dbHelper = dbHelper ?? DbHelper.instance;

  final DbHelper _dbHelper;
  static const String table = 'vehicules';

  Future<int> inserer(Vehicule vehicule) async {
    final db = await _dbHelper.database;
    return db.insert(
      table,
      vehicule.toSqliteMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<int> modifier(Vehicule vehicule) async {
    if (vehicule.id == null) {
      throw ArgumentError('Le véhicule à modifier doit avoir un id.');
    }
    final db = await _dbHelper.database;
    return db.update(
      table,
      vehicule.toSqliteMap(),
      where: 'id = ?',
      whereArgs: [vehicule.id],
    );
  }

  Future<int> supprimer(int id) async {
    final db = await _dbHelper.database;
    return db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  Future<Vehicule?> trouverParId(int id) async {
    final db = await _dbHelper.database;
    final lignes = await db.query(
      table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (lignes.isEmpty) return null;
    return Vehicule.fromSqliteMap(lignes.first);
  }

  Future<Vehicule?> trouverParImmatriculation(String immatriculation) async {
    final db = await _dbHelper.database;
    final lignes = await db.query(
      table,
      where: 'UPPER(immatriculation) = ?',
      whereArgs: [immatriculation.trim().toUpperCase()],
      limit: 1,
    );
    if (lignes.isEmpty) return null;
    return Vehicule.fromSqliteMap(lignes.first);
  }

  Future<bool> existeImmatriculation(
    String immatriculation, {
    int? saufId,
  }) async {
    final db = await _dbHelper.database;
    final lignes = await db.query(
      table,
      columns: ['id'],
      where: 'UPPER(immatriculation) = ?${saufId != null ? ' AND id != ?' : ''}',
      whereArgs: [immatriculation.trim().toUpperCase(), ?saufId],
      limit: 1,
    );
    return lignes.isNotEmpty;
  }

  Future<List<Vehicule>> lister() async {
    final db = await _dbHelper.database;
    final lignes = await db.query(table, orderBy: 'immatriculation ASC');
    return lignes.map(Vehicule.fromSqliteMap).toList();
  }

  /// Recherche par immatriculation, marque/modèle ou conducteur affecté.
  Future<List<Vehicule>> rechercher(String terme) async {
    final db = await _dbHelper.database;
    final motif = '%${terme.trim()}%';
    final lignes = await db.rawQuery('''
      SELECT v.* FROM $table v
      LEFT JOIN conducteurs c ON v.conducteur_id = c.id
      WHERE v.immatriculation LIKE ?
         OR v.marque_modele LIKE ?
         OR c.nom LIKE ?
         OR c.prenom LIKE ?
      ORDER BY v.immatriculation ASC
    ''', [motif, motif, motif, motif]);
    return lignes.map(Vehicule.fromSqliteMap).toList();
  }

  Future<int> mettreAJourKilometrage(int id, double kilometrage) async {
    final db = await _dbHelper.database;
    return db.update(
      table,
      {'kilometrage': kilometrage},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> affecterConducteur(int vehiculeId, int? conducteurId) async {
    final db = await _dbHelper.database;
    return db.update(
      table,
      {'conducteur_id': conducteurId},
      where: 'id = ?',
      whereArgs: [vehiculeId],
    );
  }

  Future<int> compter({bool seulementActifs = false}) async {
    final db = await _dbHelper.database;
    final resultat = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM $table'
      "${seulementActifs ? " WHERE etat = 'actif'" : ''}",
    );
    return (resultat.first['total'] as int?) ?? 0;
  }
}
