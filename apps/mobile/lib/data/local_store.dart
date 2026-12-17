import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local-first SQLite schema. Derived events only; no video stored.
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
}
