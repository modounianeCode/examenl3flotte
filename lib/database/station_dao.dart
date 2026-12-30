import 'package:sqflite/sqflite.dart';

import '../models/station.dart';
import 'db_helper.dart';

/// Opérations CRUD sur la table locale `stations`.
class StationDao {
  StationDao({DbHelper? dbHelper}) : _dbHelper = dbHelper ?? DbHelper.instance;

  final DbHelper _dbHelper;
  static const String table = 'stations';

  Future<int> inserer(Station station) async {
    final db = await _dbHelper.database;
    return db.insert(
      table,
      station.toSqliteMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> modifier(Station station) async {
    if (station.id == null) {
      throw ArgumentError('La station à modifier doit avoir un id.');
    }
    final db = await _dbHelper.database;
    return db.update(
      table,
      station.toSqliteMap(),
      where: 'id = ?',
      whereArgs: [station.id],
    );
  }

  Future<int> changerActif(int id, bool actif) async {
    final db = await _dbHelper.database;
    return db.update(
      table,
      {'actif': actif ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> supprimer(int id) async {
    final db = await _dbHelper.database;
    return db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  Future<Station?> trouverParId(int id) async {
    final db = await _dbHelper.database;
    final lignes = await db.query(
      table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (lignes.isEmpty) return null;
    return Station.fromSqliteMap(lignes.first);
  }

  Future<List<Station>> lister({bool inclureInactives = true}) async {
    final db = await _dbHelper.database;
    final lignes = await db.query(
      table,
      where: inclureInactives ? null : 'actif = 1',
      orderBy: 'nom ASC',
    );
    return lignes.map(Station.fromSqliteMap).toList();
  }

  Future<List<Station>> rechercher(String terme, {bool inclureInactives = true}) async {
    final db = await _dbHelper.database;
    final motif = '%${terme.trim()}%';
    final clauses = [
      '(nom LIKE ? OR ville LIKE ? OR adresse LIKE ?)',
      if (!inclureInactives) 'actif = 1',
    ];
    final lignes = await db.query(
      table,
      where: clauses.join(' AND '),
      whereArgs: [motif, motif, motif],
      orderBy: 'nom ASC',
    );
    return lignes.map(Station.fromSqliteMap).toList();
  }

  Future<int> compter({bool seulementActives = false}) async {
    final db = await _dbHelper.database;
    final resultat = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM $table'
      '${seulementActives ? ' WHERE actif = 1' : ''}',
    );
    return (resultat.first['total'] as int?) ?? 0;
  }
}
