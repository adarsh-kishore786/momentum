import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/data/backup_exception.dart';
import 'package:momentum/data/backup_repository.dart';
import 'package:momentum/notifiers/backup_notifier.dart';

class _FakeBackupRepository implements BackupRepository {
  _FakeBackupRepository({this.exportFile, this.exportError, this.importError});

  final File? exportFile;
  final BackupException? exportError;
  final BackupException? importError;
  String? importedPath;

  @override
  Future<File> prepareExport() async {
    if (exportError != null) throw exportError!;
    return exportFile!;
  }

  @override
  Future<void> importFrom(String sourcePath) async {
    importedPath = sourcePath;
    if (importError != null) throw importError!;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ProviderContainer containerFor(BackupRepository repo) {
    final container = ProviderContainer(
      overrides: [backupRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('export returns the file and reports success', () async {
    final file = File('/tmp/export.mbak');
    final container = containerFor(_FakeBackupRepository(exportFile: file));

    final result = await container
        .read(backupNotifierProvider.notifier)
        .export();

    expect(result, file);
    expect(container.read(backupNotifierProvider).status, BackupStatus.success);
  });

  test('export failure stores an error state', () async {
    final container = containerFor(
      _FakeBackupRepository(
        exportError: const BackupIOException('export failed'),
      ),
    );

    final result = await container
        .read(backupNotifierProvider.notifier)
        .export();

    expect(result, isNull);
    final state = container.read(backupNotifierProvider);
    expect(state.status, BackupStatus.error);
    expect(state.message, 'export failed');
  });

  test('import success reports success and passes the path', () async {
    final repo = _FakeBackupRepository();
    final container = containerFor(repo);

    final ok = await container
        .read(backupNotifierProvider.notifier)
        .import('/tmp/backup.mbak');

    expect(ok, isTrue);
    expect(repo.importedPath, '/tmp/backup.mbak');
    expect(container.read(backupNotifierProvider).status, BackupStatus.success);
  });

  test('import failure reports an error state', () async {
    final container = containerFor(
      _FakeBackupRepository(importError: const InvalidBackupFileException()),
    );

    final ok = await container
        .read(backupNotifierProvider.notifier)
        .import('/tmp/bad.mbak');

    expect(ok, isFalse);
    final state = container.read(backupNotifierProvider);
    expect(state.status, BackupStatus.error);
    expect(state.message, 'Selected file is not a valid Momentum backup.');
  });
}
