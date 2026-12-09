import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/backup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('encrypted backup opens only with its passphrase', () async {
    final plain = jsonEncode({
      'app': 'baseera',
      'v': 1,
      'data': {
        'settings-v1': {'t': 's', 'v': '{"theme":"nest"}'},
      },
    });
    final env = await encryptBackupJson(plain, 'secret123');
    expect(env, isNotNull, reason: 'encryption must produce a file');
    expect(env!.contains('"theme"'), isFalse, reason: 'the file must not carry the data in the clear');
    final map = jsonDecode(env) as Map<String, dynamic>;
    expect(map['enc'], 'aes-256-gcm');
    expect(map['v'], 2);

    final ok = await decryptBackupJson(map, 'secret123');
    expect(ok?['settings-v1']?['v'], '{"theme":"nest"}');

    final bad = await decryptBackupJson(map, 'wrong-pass');
    expect(bad, isNull, reason: 'a wrong passphrase must not open it');
  });

  test('restore writes the entries back', () async {
    SharedPreferences.setMockInitialValues({});
    final plain = jsonEncode({
      'app': 'baseera',
      'v': 1,
      'data': {
        'settings-v1': {'t': 's', 'v': '{"theme":"nest"}'},
        'wird-v1': {'t': 's', 'v': '{"target":5}'},
      },
    });
    final env = jsonDecode((await encryptBackupJson(plain, 'secret123'))!) as Map<String, dynamic>;
    final picked = PickedBackup.encrypted(env);
    expect(await restoreFrom(picked, pass: 'wrong-pass'), isFalse);
    expect(await restoreFrom(picked, pass: 'secret123'), isTrue);
    final p = await SharedPreferences.getInstance();
    expect(p.getString('settings-v1'), '{"theme":"nest"}');
    expect(p.getString('wird-v1'), '{"target":5}');
  });

  test('an old plain backup still restores', () async {
    SharedPreferences.setMockInitialValues({});
    final plain = jsonDecode(jsonEncode({
      'app': 'baseera',
      'v': 1,
      'data': {
        'settings-v1': {'t': 's', 'v': '{"theme":"night"}'},
      },
    })) as Map<String, dynamic>;
    final picked = PickedBackup.plain(plain['data'] as Map<String, dynamic>);
    expect(await restoreFrom(picked), isTrue);
    final p = await SharedPreferences.getInstance();
    expect(p.getString('settings-v1'), '{"theme":"night"}');
  });
}
