import 'package:sqflite/sqflite.dart';

import '../models/utilisateur.dart';
import 'db_helper.dart';

/// Opérations CRUD sur la table locale `users`.
class UtilisateurDao {
  UtilisateurDao({DbHelper? dbHelper}) : _dbHelper = dbHelper ?? DbHelper.instance;

  final DbHelper _dbHelper;
  static const String table = 'users';

  Future<int> inserer(Utilisateur utilisateur) async {
    final db = await _dbHelper.database;
    return db.insert(
      table,
      utilisateur.toSqliteMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Insère ou met à jour l'utilisateur identifié par son uid Firebase.
  Future<void> enregistrer(Utilisateur utilisateur) async {
    final db = await _dbHelper.database;
    final existant = await trouverParUid(utilisateur.uidDistant);
    if (existant == null) {
      await db.insert(
        table,
        utilisateur.toSqliteMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await db.update(
        table,
        utilisateur.copyWith(id: existant.id).toSqliteMap(),
        where: 'uid_distant = ?',
        whereArgs: [utilisateur.uidDistant],
      );
    }
  }

  Future<Utilisateur?> trouverParUid(String uidDistant) async {
    final db = await _dbHelper.database;
    final lignes = await db.query(
      table,
      where: 'uid_distant = ?',
      whereArgs: [uidDistant],
      limit: 1,
    );
    if (lignes.isEmpty) return null;
    return Utilisateur.fromSqliteMap(lignes.first);
  }

  Future<Utilisateur?> trouverParEmail(String email) async {
    final db = await _dbHelper.database;
    final lignes = await db.query(
      table,
      where: 'LOWER(email) = ?',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );
    if (lignes.isEmpty) return null;
    return Utilisateur.fromSqliteMap(lignes.first);
  }

  Future<List<Utilisateur>> listerTous() async {
    final db = await _dbHelper.database;
    final lignes = await db.query(table, orderBy: 'nom ASC, prenom ASC');
    return lignes.map(Utilisateur.fromSqliteMap).toList();
  }

  Future<int> supprimerParUid(String uidDistant) async {
    final db = await _dbHelper.database;
    return db.delete(table, where: 'uid_distant = ?', whereArgs: [uidDistant]);
  }

  Future<int> vider() async {
    final db = await _dbHelper.database;
    return db.delete(table);
  }
}
