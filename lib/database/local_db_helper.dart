import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

class LocalDbHelper {
  static final LocalDbHelper instance = LocalDbHelper._init();
  static Database? _database;

  LocalDbHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('pos_offline_v5.db'); // Incremented to v5
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    String path;
    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      final docDir = await getApplicationSupportDirectory();
      path = join(docDir.path, filePath);
    } else {
      final dbPath = await getDatabasesPath();
      path = join(dbPath, filePath);
    }

    return await openDatabase(
      path,
      version: 5,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute(
        '''CREATE TABLE users (username TEXT PRIMARY KEY, password_hash TEXT NOT NULL, location_id INTEGER, location_name TEXT, token TEXT)''');
    await db.execute(
        '''CREATE TABLE products_cache (id INTEGER PRIMARY KEY AUTOINCREMENT, data TEXT NOT NULL)''');
    await db.execute(
        '''CREATE TABLE categories_cache (id INTEGER PRIMARY KEY AUTOINCREMENT, data TEXT NOT NULL)''');
    await db.execute(
        '''CREATE TABLE salesmen_cache (id INTEGER PRIMARY KEY AUTOINCREMENT, data TEXT NOT NULL)''');
    await db.execute(
        '''CREATE TABLE stock_cache (id INTEGER PRIMARY KEY AUTOINCREMENT, data TEXT NOT NULL)''');
    await db.execute(
        '''CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT)''');
    await db.execute(
        '''CREATE TABLE guest_types_cache (id INTEGER PRIMARY KEY AUTOINCREMENT, data TEXT NOT NULL)''');
    await db.execute(
        '''CREATE TABLE tables_cache (id INTEGER PRIMARY KEY AUTOINCREMENT, data TEXT NOT NULL)''');

    await db.execute('''
      CREATE TABLE hybrid_sync_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sync_date TEXT NOT NULL,
        summary TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE local_bills (
        local_id TEXT PRIMARY KEY,
        server_id INTEGER,
        bill_number INTEGER,
        location_id INTEGER,
        customer_id INTEGER,
        employee_id INTEGER,
        shift_id INTEGER,
        total_amount REAL,
        payment_method TEXT,
        payment_details_json TEXT,
        items_json TEXT,
        discount_amount REAL,
        discount_type TEXT,
        discount_reason TEXT,
        sync_status INTEGER DEFAULT 0,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE local_guest_bills (
        local_id TEXT PRIMARY KEY,
        server_id INTEGER,
        guest_bill_number INTEGER,
        location_id INTEGER,
        guest_type_id INTEGER,
        shift_id INTEGER,
        total_amount REAL,
        items_json TEXT,
        sync_status INTEGER DEFAULT 0,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE held_bills (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        location_id INTEGER,
        salesman_name TEXT,
        items_json TEXT,
        created_at TEXT
      )
    ''');

    // Hybrid Specific Bills (Updated with guest fields)
    await db.execute('''
      CREATE TABLE local_hybrid_bills (
        local_id TEXT PRIMARY KEY,
        server_id INTEGER,
        type TEXT,
        location_id INTEGER,
        salesman_id INTEGER,
        salesman_code TEXT,
        salesman_name TEXT,
        table_no TEXT,
        payment_method TEXT,
        total_amount REAL,
        items_json TEXT,
        b2b_details_json TEXT,
        guest_type TEXT,
        guest_name TEXT,
        sync_status INTEGER DEFAULT 0,
        created_at TEXT
      )
    ''');
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 5) {
      try {
        await db.execute(
            "ALTER TABLE local_hybrid_bills ADD COLUMN guest_type TEXT;");
        await db.execute(
            "ALTER TABLE local_hybrid_bills ADD COLUMN guest_name TEXT;");
      } catch (e) {
        // Ignore if columns already exist
      }
    }
  }

  Future<int> getNextBillNumber() async {
    final db = await instance.database;
    final result = await db
        .query('settings', where: 'key = ?', whereArgs: ['latest_bill_number']);
    int current = 0;
    if (result.isNotEmpty) {
      current = int.parse(result.first['value'].toString());
    }
    current++;
    await db.insert(
        'settings', {'key': 'latest_bill_number', 'value': current.toString()},
        conflictAlgorithm: ConflictAlgorithm.replace);
    return current;
  }

  Future<int> getNextGuestBillNumber() async {
    final db = await instance.database;
    final result = await db.query('settings',
        where: 'key = ?', whereArgs: ['latest_guest_bill_number']);
    int current = 0;
    if (result.isNotEmpty) {
      current = int.parse(result.first['value'].toString());
    }
    current++;
    await db.insert('settings',
        {'key': 'latest_guest_bill_number', 'value': current.toString()},
        conflictAlgorithm: ConflictAlgorithm.replace);
    return current;
  }
}
