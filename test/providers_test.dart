import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/data/database_helper.dart';
import 'package:momentum/data/daos/idea_dao.dart';
import 'package:momentum/data/daos/project_dao.dart';
import 'package:momentum/data/daos/session_dao.dart';
import 'package:momentum/data/repository.dart';
import 'package:momentum/data/settings_repository.dart';
import 'package:momentum/providers/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  tearDown(() async {
    await DatabaseHelper.instance.closeForFileOp();
  });

  test('providers construct the database, DAOs and repositories', () async {
    SharedPreferences.setMockInitialValues({});
    final helper = DatabaseHelper.instance;
    await helper.closeForFileOp();
    final dbPath = await helper.databasePath;
    await databaseFactory.deleteDatabase(dbPath);

    final container = ProviderContainer();
    addTearDown(container.dispose);

    final db = await container.read(databaseProvider.future);
    expect(db.isOpen, isTrue);
    expect(dbPath, endsWith('momentum.db'));

    expect(await container.read(projectDaoProvider.future), isA<ProjectDao>());
    expect(await container.read(sessionDaoProvider.future), isA<SessionDao>());
    expect(await container.read(ideaDaoProvider.future), isA<IdeaDao>());

    final repository = await container.read(repositoryProvider.future);
    expect(repository, isA<SqfliteRepository>());

    await container.read(sharedPreferencesProvider.future);
    expect(
      container.read(settingsRepositoryProvider),
      isA<SharedPreferencesSettingsRepository>(),
    );
  });

  test('exportDatabase writes a copy of the database', () async {
    final helper = DatabaseHelper.instance;
    final db = await helper.database;
    final tempDir = await Directory.systemTemp.createTemp(
      'momentum_export_test_',
    );
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    await helper.exportDatabase(db, tempDir.path);

    final files = tempDir.listSync();
    expect(files, hasLength(1));
    expect(files.single.path, endsWith('.db'));
  });
}
