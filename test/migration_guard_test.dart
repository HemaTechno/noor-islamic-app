import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('no save while the old-app migration is still running', () async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    await sp.remove('settings-v4');

    SettingsStore.migrationPending = true;
    await SettingsStore.save();
    expect(sp.getString('settings-v4'), isNull,
        reason: 'a save during migration would overwrite what it writes');

    SettingsStore.migrationPending = false;
    await SettingsStore.save();
    expect(sp.getString('settings-v4'), isNotNull);
  });
}
