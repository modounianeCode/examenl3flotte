import 'package:sqflite/sqflite.dart';

import '../models/bon_carburant.dart';
import '../utils/constantes.dart';
import 'db_helper.dart';

/// Opérations CRUD et requêtes sur la table locale `bons_carburant`.
class BonDao {
  BonDao({DbHelper? dbHelper}) : _dbHelper = dbHelper ?? DbHelper.instance;

  final DbHelper _dbHelper;
  static const String table = 'bons_carburant';

  Future<int> inserer(BonCarburant bon) async {
    final db = await _dbHelper.database;
    return db.insert(
      table,
      bon.toSqliteMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<int> modifier(BonCarburant bon) async {
    if (bon.id == null) {
      throw ArgumentError('Le bon à modifier doit avoir un id.');
    }
    final db = await _dbHelper.database;
    return db.update(
      table,
      bon.toSqliteMap(),
      where: 'id = ?',
      whereArgs: [bon.id],
    );
  }

  Future<int> supprimer(int id) async {
    final db = await _dbHelper.database;
    return db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  Future<BonCarburant?> trouverParId(int id) async {
    final db = await _dbHelper.database;
    final lignes = await db.query(
      table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (lignes.isEmpty) return null;
    return BonCarburant.fromSqliteMap(lignes.first);
  }

  Future<BonCarburant?> trouverParNumeroBon(String numeroBon) async {
    final db = await _dbHelper.database;
    final lignes = await db.query(
      table,
      where: 'UPPER(numero_bon) = ?',
      whereArgs: [numeroBon.trim().toUpperCase()],
      limit: 1,
    );
    if (lignes.isEmpty) return null;
    return BonCarburant.fromSqliteMap(lignes.first);
  }

  Future<bool> existeNumeroBon(String numeroBon, {int? saufId}) async {
    final existant = await trouverParNumeroBon(numeroBon);
    if (existant == null) return false;
    return saufId == null || existant.id != saufId;
  }

  /// Anti-doublon : même numéro de bon OU mêmes données clés
  /// (véhicule, date/heure, litres, montant).
  Future<bool> existeDoublon({
    required String numeroBon,
    required int vehiculeId,
    required DateTime dateHeure,
    required double litres,
    required double montant,
    int? saufId,
  }) async {
    final db = await _dbHelper.database;
    final lignes = await db.query(
      table,
      columns: ['id'],
      where: '''
        ((UPPER(numero_bon) = ?)
         OR (vehicule_id = ?
             AND date_heure = ?
             AND ABS(litres - ?) < 0.01
             AND ABS(montant - ?) < 1))
        ${saufId != null ? 'AND id != ?' : ''}
      ''',
      whereArgs: [
        numeroBon.trim().toUpperCase(),
        vehiculeId,
        dateHeure.toIso8601String(),
        litres,
        montant,
        ?saufId,
      ],
      limit: 1,
    );
    return lignes.isNotEmpty;
  }

  /// Liste filtrée des bons (recherche + filtres date, véhicule, conducteur,
  /// station, statut, synchro).
  Future<List<BonCarburant>> lister({
    DateTime? dateDebut,
    DateTime? dateFin,
    int? vehiculeId,
    int? conducteurId,
    int? stationId,
    String? statut,
    String? statutSync,
    String? recherche,
  }) async {
    final db = await _dbHelper.database;
    final conditions = <String>[];
    final args = <Object?>[];

    if (dateDebut != null) {
      conditions.add('date_heure >= ?');
      args.add(dateDebut.toIso8601String());
    }
    if (dateFin != null) {
      conditions.add('date_heure <= ?');
      args.add(dateFin.toIso8601String());
    }
    if (vehiculeId != null) {
      conditions.add('vehicule_id = ?');
      args.add(vehiculeId);
    }
    if (conducteurId != null) {
      conditions.add('conducteur_id = ?');
      args.add(conducteurId);
    }
    if (stationId != null) {
      conditions.add('station_id = ?');
      args.add(stationId);
    }
    if (statut != null && statut.isNotEmpty) {
      conditions.add('statut = ?');
      args.add(statut);
    }
    if (statutSync != null && statutSync.isNotEmpty) {
      conditions.add('statut_sync = ?');
      args.add(statutSync);
    }
    if (recherche != null && recherche.trim().isNotEmpty) {
      final motif = '%${recherche.trim()}%';
      conditions.add('''
        (numero_bon LIKE ?
         OR vehicule_id IN (
           SELECT id FROM vehicules
           WHERE immatriculation LIKE ? OR marque_modele LIKE ?
         )
         OR conducteur_id IN (
           SELECT id FROM conducteurs
           WHERE nom LIKE ? OR prenom LIKE ?
         )
         OR station_id IN (
           SELECT id FROM stations WHERE nom LIKE ? OR ville LIKE ?
         ))
      ''');
      args.addAll([motif, motif, motif, motif, motif, motif, motif]);
    }

    final lignes = await db.query(
      table,
      where: conditions.isEmpty ? null : conditions.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'date_heure DESC, id DESC',
    );
    return lignes.map(BonCarburant.fromSqliteMap).toList();
  }

  Future<int> mettreAJourStatut(int id, String statut) async {
    final db = await _dbHelper.database;
    return db.update(
      table,
      {'statut': statut},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> mettreAJourStatutSync(int id, String statutSync) async {
    final db = await _dbHelper.database;
    return db.update(
      table,
      {'statut_sync': statutSync},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<BonCarburant>> listerNonSynchronises() async {
    return lister(statutSync: Constantes.syncEnAttente);
  }

  Future<int> compter() async {
    final db = await _dbHelper.database;
    final resultat = await db.rawQuery('SELECT COUNT(*) AS total FROM $table');
    return (resultat.first['total'] as int?) ?? 0;
  }

  /// Kilométrage maximal enregistré pour un véhicule (hors bon `saufId`).
  Future<double?> kilometrageMaxVehicule(int vehiculeId, {int? saufId}) async {
    final db = await _dbHelper.database;
    final resultat = await db.rawQuery(
      'SELECT MAX(kilometrage) AS maxi FROM $table '
      'WHERE vehicule_id = ?${saufId != null ? ' AND id != ?' : ''}',
      [vehiculeId, ?saufId],
    );
    final valeur = resultat.first['maxi'];
    return (valeur as num?)?.toDouble();
  }
}
