import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momentum/data/settings_repository.dart';
import 'package:momentum/models/settings.dart';
import 'package:momentum/notifiers/settings_notifier.dart';
import 'package:momentum/providers/providers.dart';

class _FakeSettingsRepository implements SettingsRepository {
  _FakeSettingsRepository({
    this.settings = const Settings(),
    this.throwOnGet = false,
    this.throwOnSave = false,
  });

  Settings settings;
  final bool throwOnGet;
  final bool throwOnSave;
  int saveCalls = 0;

  @override
  Future<Settings> getSettings() async {
    if (throwOnGet) {
      throw SettingsRepositoryException('read failed');
    }
    return settings;
  }

  @override
  Future<void> saveSettings(Settings settings) async {
    saveCalls++;
    if (throwOnSave) {
      throw SettingsRepositoryException('write failed');
    }
    this.settings = settings;
  }
}

void main() {
  ProviderContainer containerFor(SettingsRepository repo) {
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('build returns stored settings', () async {
    final repo = _FakeSettingsRepository(
      settings: const Settings(themeMode: ThemeMode.dark),
    );
    final container = containerFor(repo);

    final settings = await container.read(settingsProvider.future);
    expect(settings.themeMode, ThemeMode.dark);
  });

  test('build falls back to defaults when reading fails', () async {
    final container = containerFor(_FakeSettingsRepository(throwOnGet: true));

    final settings = await container.read(settingsProvider.future);
    expect(settings.themeMode, ThemeMode.system);
  });

  test('setThemeMode saves changes and skips no-op changes', () async {
    final repo = _FakeSettingsRepository();
    final container = containerFor(repo);
    await container.read(settingsProvider.future);

    await container
        .read(settingsProvider.notifier)
        .setThemeMode(ThemeMode.light);
    expect(repo.saveCalls, 1);
    expect(container.read(settingsProvider).value!.themeMode, ThemeMode.light);

    // Same mode again does nothing.
    await container
        .read(settingsProvider.notifier)
        .setThemeMode(ThemeMode.light);
    expect(repo.saveCalls, 1);
  });

  test('setThemeMode exposes save failures as AsyncError', () async {
    final repo = _FakeSettingsRepository(throwOnSave: true);
    final container = containerFor(repo);
    await container.read(settingsProvider.future);

    await container
        .read(settingsProvider.notifier)
        .setThemeMode(ThemeMode.dark);

    expect(container.read(settingsProvider).hasError, isTrue);
  });
}
