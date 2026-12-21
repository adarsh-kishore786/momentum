import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momentum/data/settings_repository.dart';
import 'package:momentum/models/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('returns defaults when no settings are stored', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = SharedPreferencesSettingsRepository(prefs);

    final settings = await repo.getSettings();
    expect(settings.themeMode, ThemeMode.system);
  });

  test('saves and reads settings', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = SharedPreferencesSettingsRepository(prefs);

    await repo.saveSettings(const Settings(themeMode: ThemeMode.dark));
    expect(prefs.getString(Settings.prefsKey), '{"themeMode":"dark"}');

    final loaded = await repo.getSettings();
    expect(loaded.themeMode, ThemeMode.dark);
  });

  test('throws when stored settings are not valid JSON', () async {
    SharedPreferences.setMockInitialValues({Settings.prefsKey: 'not json'});
    final prefs = await SharedPreferences.getInstance();
    final repo = SharedPreferencesSettingsRepository(prefs);

    await expectLater(
      repo.getSettings(),
      throwsA(
        isA<SettingsRepositoryException>().having(
          (e) => e.message,
          'message',
          'Stored settings are not valid JSON',
        ),
      ),
    );
  });

  test('throws when stored settings are not a JSON object', () async {
    SharedPreferences.setMockInitialValues({Settings.prefsKey: '[1,2]'});
    final prefs = await SharedPreferences.getInstance();
    final repo = SharedPreferencesSettingsRepository(prefs);

    await expectLater(
      repo.getSettings(),
      throwsA(
        isA<SettingsRepositoryException>().having(
          (e) => e.message,
          'message',
          'Stored settings are not a JSON object',
        ),
      ),
    );
  });

  test('SettingsRepositoryException toString includes optional cause', () {
    expect(
      SettingsRepositoryException('failed').toString(),
      'SettingsRepositoryException: failed',
    );
    expect(
      SettingsRepositoryException('failed', 'cause').toString(),
      'SettingsRepositoryException: failed (cause: cause)',
    );
  });
}
