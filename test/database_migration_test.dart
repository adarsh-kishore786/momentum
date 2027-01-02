import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/data/daos/project_dao.dart';
import 'package:momentum/data/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  /// The v1 project schema, as shipped before the `notes` column existed.
  const v1ProjectSql = '''
      CREATE TABLE project (
        id          INTEGER      PRIMARY KEY AUTOINCREMENT,
        name        TEXT         NOT NULL,
        description TEXT         NOT NULL,
        status      TEXT         NOT NULL
          DEFAULT 'planned'
          CHECK (status IN ('planned', 'active', 'archived'))
      )
    ''';

  Directory? tempDir;
  late String dbPath;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('momentum_migration_test');
    dbPath = '${tempDir!.path}/momentum.db';
  });

  tearDown(() async {
    await tempDir?.delete(recursive: true);
  });

  test(
    'fresh install creates schema at current version with notes column',
    () async {
      final db = await databaseFactory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: DatabaseHelper.schemaVersion,
          onCreate: DatabaseHelper.createDB,
        ),
      );
      addTearDown(db.close);

      final columns = await db.rawQuery('PRAGMA table_info(project)');
      final names = columns.map((c) => c['name']).toList();
      expect(
        names,
        containsAll(['id', 'name', 'description', 'notes', 'status']),
      );
      expect(await db.getVersion(), DatabaseHelper.schemaVersion);
    },
  );

  test(
    'v1 database migrates to v2: notes column added, existing data kept',
    () async {
      // 1. Create a legacy v1 database (no notes column) with one project.
      final legacy = await databaseFactory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute(v1ProjectSql);
            await db.execute(
              "INSERT INTO project (name, description, status) "
              "VALUES ('Legacy', 'old desc', 'active')",
            );
          },
        ),
      );
      await legacy.close();

      // 2. Re-open through the current schema definitions (triggers upgradeDB).
      final db = await databaseFactory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: DatabaseHelper.schemaVersion,
          onCreate: DatabaseHelper.createDB,
          onUpgrade: DatabaseHelper.upgradeDB,
        ),
      );
      addTearDown(db.close);

      expect(await db.getVersion(), DatabaseHelper.schemaVersion);

      final columns = await db.rawQuery('PRAGMA table_info(project)');
      final notesColumn = columns.firstWhere((c) => c['name'] == 'notes');
      expect(notesColumn['dflt_value'], "''");
      expect(notesColumn['notnull'], 1);

      // 3. Existing row survives and reads back with empty notes.
      final dao = ProjectDao(db: db);
      final project = await dao.getById(1);
      expect(project.name, 'Legacy');
      expect(project.description, 'old desc');
      expect(project.notes, '');

      // 4. Notes can be written and round-trip through the DAO.
      await dao.update(project.copyWith(notes: '# Hello\n\nWorld'));
      final reloaded = await dao.getById(1);
      expect(reloaded.notes, '# Hello\n\nWorld');
    },
  );

  test('opening an already-migrated database is a no-op', () async {
    final legacy = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute(v1ProjectSql);
          await db.execute(
            "INSERT INTO project (name, description, status) "
            "VALUES ('Stable', '', 'planned')",
          );
        },
      ),
    );
    await legacy.close();

    // Migrate once...
    final db = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: DatabaseHelper.schemaVersion,
        onCreate: DatabaseHelper.createDB,
        onUpgrade: DatabaseHelper.upgradeDB,
      ),
    );
    await db.close();

    // ...then re-open at the same version: upgradeDB must not run again.
    final reopened = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: DatabaseHelper.schemaVersion,
        onCreate: (db, version) => fail('onCreate must not run'),
        onUpgrade: (db, oldV, newV) => fail('onUpgrade must not run'),
      ),
    );
    addTearDown(reopened.close);

    final dao = ProjectDao(db: reopened);
    final project = await dao.getById(1);
    expect(project.name, 'Stable');
    expect(project.notes, '');
  });
}
