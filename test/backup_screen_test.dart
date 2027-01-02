import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/data/backup_exception.dart';
import 'package:momentum/data/backup_repository.dart';
import 'package:momentum/notifiers/backup_notifier.dart';
import 'package:momentum/screens/backup_screen.dart';

/// A repository fake that returns a real temp file, so the screen's
/// `readAsBytes()` / `copy()` calls behave like production code.
class _FakeBackupRepository implements BackupRepository {
  _FakeBackupRepository(
    this._exportFile, [
    this._exportError,
    this._importError,
  ]);

  final File _exportFile;
  final BackupException? _exportError;
  final BackupException? _importError;
  String? importedPath;

  @override
  Future<File> prepareExport() async {
    final error = _exportError;
    if (error != null) throw error;
    return _exportFile;
  }

  @override
  Future<void> importFrom(String sourcePath) async {
    importedPath = sourcePath;
    final error = _importError;
    if (error != null) throw error;
  }
}

/// Minimal [PlatformFile] for tests; only [name], [uri] and [path] are used.
final class _FakePlatformFile extends PlatformFile {
  _FakePlatformFile(this.name, this.uri);

  @override
  final String name;

  @override
  final Uri uri;

  @override
  XFile get xFile => XFile(uri.toFilePath(), name: name);

  @override
  int? lengthSync() => null;

  @override
  Future<int?> length() async => null;

  @override
  Future<Uint8List> readAsBytes() => xFile.readAsBytes();

  @override
  Stream<Uint8List> readAsByteStream() => xFile.openRead();
}

/// Replaces `FilePickerPlatform.instance` so no real save dialog opens.
class _FakeFilePickerPlatform extends FilePickerPlatform {
  _FakeFilePickerPlatform(
    this._result, {
    this.pickResult,
    this.throwOnPick = false,
  });

  final Uri? Function() _result;
  final PlatformFile? pickResult;
  final bool throwOnPick;
  int saveFileCalls = 0;
  int pickFileCalls = 0;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    saveFileCalls++;
    final uri = _result();
    if (uri != null && uri.scheme == 'file') {
      await File(uri.toFilePath()).writeAsBytes(bytes);
    }
    return uri;
  }

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    pickFileCalls++;
    if (throwOnPick) throw Exception('picker broke');
    return pickResult;
  }
}

void main() {
  late Directory tempDir;
  late File exportFile;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('momentum_backup_test_');
    exportFile = File('${tempDir.path}/source.mbak');
    await exportFile.writeAsBytes(const [1, 2, 3]);
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  /// The screen's onTap alternates between real async work (dart:io) and
  /// continuations in the fake-async zone. runAsync lets the former finish;
  /// pump flushes the latter. Interleave the two so neither side waits on the
  /// other — waiting inside runAsync for a fake-zone signal would deadlock.
  Future<void> settleRealAsync(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pump();
  }

  Future<void> pumpScreen(WidgetTester tester, BackupRepository repo) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [backupRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: BackupScreen()),
      ),
    );
    await tester.pump();
  }

  testWidgets('cancelling the save picker does not show "Backup saved"', (
    tester,
  ) async {
    final picker = _FakeFilePickerPlatform(() => null);
    FilePickerPlatform.instance = picker;
    final repo = _FakeBackupRepository(exportFile);

    await pumpScreen(tester, repo);
    await tester.tap(find.text('Export as SQLite DB'));
    await settleRealAsync(tester);

    expect(picker.saveFileCalls, 1);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Backup saved'), findsNothing);
  });

  testWidgets(
    'a completed save shows "Backup saved" and writes the destination',
    (tester) async {
      final destination = '${tempDir.path}/saved.mbak';
      final picker = _FakeFilePickerPlatform(() => Uri.file(destination));
      FilePickerPlatform.instance = picker;
      final repo = _FakeBackupRepository(exportFile);

      await pumpScreen(tester, repo);
      await tester.tap(find.text('Export as SQLite DB'));
      await settleRealAsync(tester);

      expect(picker.saveFileCalls, 1);
      expect(find.text('Backup saved'), findsOneWidget);
      expect(File(destination).existsSync(), isTrue);
      expect(File(destination).readAsBytesSync(), [1, 2, 3]);
      // saveFile writes the bytes, then the temp export file is removed.
      expect(exportFile.existsSync(), isFalse);
    },
  );

  testWidgets('a failed export shows the error and never opens the picker', (
    tester,
  ) async {
    final picker = _FakeFilePickerPlatform(() => null);
    FilePickerPlatform.instance = picker;
    final repo = _FakeBackupRepository(
      exportFile,
      const BackupIOException('export blew up'),
    );

    await pumpScreen(tester, repo);
    await tester.tap(find.text('Export as SQLite DB'));
    await settleRealAsync(tester);

    expect(picker.saveFileCalls, 0);
    expect(find.text('export blew up'), findsOneWidget);
    expect(find.text('Backup saved'), findsNothing);
  });

  testWidgets('shows an error when writing the backup fails', (tester) async {
    final picker = _FakeFilePickerPlatform(
      () => Uri.file('/nonexistent/dir/out.mbak'),
    );
    FilePickerPlatform.instance = picker;
    final repo = _FakeBackupRepository(exportFile);

    await pumpScreen(tester, repo);
    await tester.tap(find.text('Export as SQLite DB'));
    await settleRealAsync(tester);

    expect(
      find.text('An error occured while saving the backup'),
      findsOneWidget,
    );
    expect(find.text('Backup saved'), findsNothing);
  });

  testWidgets('cancelling the import confirmation does not open picker', (
    tester,
  ) async {
    final picker = _FakeFilePickerPlatform(() => null);
    FilePickerPlatform.instance = picker;
    final repo = _FakeBackupRepository(exportFile);

    await pumpScreen(tester, repo);
    await tester.tap(find.text('Import from SQLite DB'));
    await tester.pumpAndSettle();
    expect(find.text('Replace all data?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(picker.pickFileCalls, 0);
    expect(repo.importedPath, isNull);
  });

  testWidgets('importing a valid file shows success', (tester) async {
    final picker = _FakeFilePickerPlatform(
      () => null,
      pickResult: _FakePlatformFile(
        'backup.mbak',
        Uri.file('/tmp/backup.mbak'),
      ),
    );
    FilePickerPlatform.instance = picker;
    final repo = _FakeBackupRepository(exportFile);

    await pumpScreen(tester, repo);
    await tester.tap(find.text('Import from SQLite DB'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace'));
    await settleRealAsync(tester);

    expect(picker.pickFileCalls, 1);
    expect(repo.importedPath, '/tmp/backup.mbak');
    expect(find.text('Import successful'), findsOneWidget);
  });

  testWidgets('importing an invalid file shows the error', (tester) async {
    final picker = _FakeFilePickerPlatform(
      () => null,
      pickResult: _FakePlatformFile('bad.mbak', Uri.file('/tmp/bad.mbak')),
    );
    FilePickerPlatform.instance = picker;
    final repo = _FakeBackupRepository(
      exportFile,
      null,
      const InvalidBackupFileException(),
    );

    await pumpScreen(tester, repo);
    await tester.tap(find.text('Import from SQLite DB'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace'));
    await settleRealAsync(tester);

    expect(
      find.text('Selected file is not a valid Momentum backup.'),
      findsOneWidget,
    );
    expect(find.text('Import successful'), findsNothing);
  });

  testWidgets('picker failure shows an error snackbar', (tester) async {
    final picker = _FakeFilePickerPlatform(() => null, throwOnPick: true);
    FilePickerPlatform.instance = picker;
    final repo = _FakeBackupRepository(exportFile);

    await pumpScreen(tester, repo);
    await tester.tap(find.text('Import from SQLite DB'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace'));
    await settleRealAsync(tester);

    expect(find.textContaining('Could not open file picker'), findsOneWidget);
    expect(repo.importedPath, isNull);
  });
}
