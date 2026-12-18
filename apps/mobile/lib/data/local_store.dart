import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class TripRecord {
  final int id; final DateTime startedAt; final DateTime? endedAt;
  final String vehicleType;
  const TripRecord(this.id, this.startedAt, this.endedAt, this.vehicleType);
}

/// Local-first SQLite. Derived events only; no video stored.
/// Consent, trips and reports persist across restarts.
class LocalStore {
  Database? _db;
  Future<Database> open() async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    _db = await openDatabase(p.join(dir, 'safedrive.db'), version: 1,
        onCreate: (db, v) async {
      await db.execute('CREATE TABLE trips(id INTEGER PRIMARY KEY, '
          'started_at TEXT, ended_at TEXT, vehicle_type TEXT)');
      await db.execute('CREATE TABLE sensor_events(id INTEGER PRIMARY KEY, '
          'trip_id INTEGER, ts TEXT, source TEXT, type TEXT, value REAL, '
          'unit TEXT, confidence REAL, quality TEXT)');
      await db.execute('CREATE TABLE alerts(id INTEGER PRIMARY KEY, '
          'trip_id INTEGER, ts TEXT, level TEXT, evidence TEXT)');
      await db.execute('CREATE TABLE consent(id INTEGER PRIMARY KEY, '
          'granted_at TEXT, scopes TEXT)');
    });
    return _db!;
  }
  Future<void> saveConsent(Set<String> scopes) async {
    final db = await open(); await db.delete('consent');
    await db.insert('consent', {
      'granted_at': DateTime.now().toUtc().toIso8601String(),
      'scopes': scopes.join(',')});
  }
  Future<Set<String>> loadConsent() async {
    final db = await open();
    final rows = await db.query('consent', limit: 1);
    if (rows.isEmpty) return {};
    final s = (rows.first['scopes'] as String?) ?? '';
    return s.isEmpty ? {} : s.split(',').toSet();
  }
  Future<int> startTrip(String vehicleType) async {
    final db = await open();
    return db.insert('trips', {
      'started_at': DateTime.now().toUtc().toIso8601String(),
      'vehicle_type': vehicleType});
  }
  Future<void> endTrip(int id) async {
    final db = await open();
    await db.update('trips',
        {'ended_at': DateTime.now().toUtc().toIso8601String()},
        where: 'id = ?', whereArgs: [id]);
  }
  Future<int> countAlerts() async {
    final db = await open();
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM alerts');
    return (rows.first['c'] as int?) ?? 0;
  }
  Future<List<TripRecord>> listTrips() async {
    final db = await open();
    final rows = await db.query('trips', orderBy: 'id DESC');
    return rows.map((r) => TripRecord(r['id'] as int,
      DateTime.parse(r['started_at'] as String),
      r['ended_at'] == null ? null : DateTime.parse(r['ended_at'] as String),
      (r['vehicle_type'] as String?) ?? '')).toList();
  }
}
