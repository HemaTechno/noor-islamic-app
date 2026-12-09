import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import './clock.dart';

/// A backup is the phone's own stored data as one file: settings, wird, favourites, marks.
/// The file is encrypted with a passphrase the person chooses (PBKDF2-HMAC-SHA256 + AES-256-GCM),
/// so it cannot be read without it and nothing depends on the phone's Keystore, which is what froze
/// the old app on his Huawei. The group membership token never leaves the phone either: a restored
/// file carries the code and the name, nothing else.
const _skipKeys = {'wird-group-v1', 'backup-armed-v1', 'restore-pre-v1'};

bool _skipKey(String k) =>
    _skipKeys.contains(k) ||
    k.startsWith('onboard-') ||
    k.startsWith('perms-') ||
    k.startsWith('cache') ||
    k.contains('-cache');

Future<String> collectBackup() async {
  final p = await SharedPreferences.getInstance();
  final data = <String, Object?>{};
  for (final k in p.getKeys()) {
    if (_skipKey(k)) continue;
    final v = p.get(k);
    if (v is String) {
      if (v.length < 400000) data[k] = {'t': 's', 'v': v};
    } else if (v is bool) {
      data[k] = {'t': 'b', 'v': v};
    } else if (v is int) {
      data[k] = {'t': 'i', 'v': v};
    } else if (v is double) {
      data[k] = {'t': 'd', 'v': v};
    } else if (v is List<String>) {
      data[k] = {'t': 'l', 'v': v};
    }
  }
  // the wird record holds the member token inside it too: strip it every time
  final entry = data['wird-v1'];
  final raw = entry is Map ? entry['v'] : null;
  if (raw is String) {
    try {
      final w = jsonDecode(raw) as Map<String, dynamic>;
      final g = w['group'];
      if (g is Map) {
        w['group'] = {'code': '${g['code'] ?? ''}', 'name': '${g['name'] ?? ''}', 'memberId': '', 'lastSync': 0};
        data['wird-v1'] = {'t': 's', 'v': jsonEncode(w)};
      }
    } catch (_) {}
  }
  return jsonEncode({'app': 'baseera', 'v': 1, 'ts': clockNow().millisecondsSinceEpoch, 'data': data});
}

const _kdfIterations = 120000;

List<int> _randomBytes(int n) {
  final r = Random.secure();
  return List<int>.generate(n, (_) => r.nextInt(256));
}

/// Encrypts the backup JSON with the person's passphrase. Returns null when it cannot.
Future<String?> encryptBackupJson(String json, String pass) async {
  try {
    final salt = _randomBytes(16);
    final kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: _kdfIterations, bits: 256);
    final key = await kdf.deriveKeyFromPassword(password: pass, nonce: salt);
    final box = await AesGcm.with256bits().encrypt(utf8.encode(json), secretKey: key);
    return jsonEncode({
      'app': 'baseera',
      'v': 2,
      'enc': 'aes-256-gcm',
      'kdf': 'pbkdf2-hmac-sha256',
      'iter': _kdfIterations,
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'mac': base64Encode(box.mac.bytes),
      'ct': base64Encode(box.cipherText),
      'ts': clockNow().millisecondsSinceEpoch,
    });
  } catch (_) {
    return null;
  }
}

/// Writes the encrypted backup to a file the person owns and opens the share sheet with it.
Future<bool> exportBackup(String pass) async {
  try {
    final json = await collectBackup();
    final env = await encryptBackupJson(json, pass);
    if (env == null) return false;
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/baseera-backup.json');
    await f.writeAsString(env);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(f.path, mimeType: 'application/json')],
      subject: 'نسخة من بصيرة',
    ));
    return true;
  } catch (_) {
    return false;
  }
}

/// A file the person picked: either an encrypted backup (v2) or an older plain one (v1).
class PickedBackup {
  final bool encrypted;
  final Map<String, dynamic>? data;
  final Map<String, dynamic>? env;
  PickedBackup.encrypted(this.env)
      : encrypted = true,
        data = null;
  PickedBackup.plain(this.data)
      : encrypted = false,
        env = null;
}

Future<PickedBackup?> pickBackupFile() async {
  try {
    final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json', 'baseera']);
    if (picked.isEmpty) return null;
    final path = picked.first.path;
    if (path == null) return null;
    final text = await File(path).readAsString();
    final j = jsonDecode(text);
    if (j is! Map || j['app'] != 'baseera') return null;
    if ('${j['v']}' == '2' && j['ct'] is String) {
      return PickedBackup.encrypted(Map<String, dynamic>.from(j));
    }
    if (j['data'] is Map) return PickedBackup.plain(Map<String, dynamic>.from(j));
    return null;
  } catch (_) {
    return null;
  }
}

/// Opens an encrypted backup with the passphrase it was made with. A wrong passphrase fails the
/// authentication tag, so nothing is returned and nothing can be written.
Future<Map<String, dynamic>?> decryptBackupJson(Map<String, dynamic> env, String pass) async {
  try {
    final salt = base64Decode('${env['salt']}');
    final nonce = base64Decode('${env['nonce']}');
    final mac = base64Decode('${env['mac']}');
    final ct = base64Decode('${env['ct']}');
    final iter = env['iter'] is int ? env['iter'] as int : _kdfIterations;
    final kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iter, bits: 256);
    final key = await kdf.deriveKeyFromPassword(password: pass, nonce: salt);
    final clear = await AesGcm.with256bits().decrypt(
      SecretBox(ct, nonce: nonce, mac: Mac(mac)),
      secretKey: key,
    );
    final j = jsonDecode(utf8.decode(clear));
    if (j is Map && j['data'] is Map) return Map<String, dynamic>.from(j['data'] as Map);
    return null;
  } catch (_) {
    return null;
  }
}

/// Writes a picked backup back into the phone's storage. An encrypted file needs the passphrase
/// it was made with; a wrong one fails the authentication tag and nothing is written.
Future<bool> restoreFrom(PickedBackup b, {String? pass}) async {
  Map? data;
  if (b.encrypted) {
    if (pass == null || pass.isEmpty) return false;
    data = await decryptBackupJson(b.env!, pass);
  } else {
    data = b.data;
  }
  if (data == null) return false;
  try {
    final p = await SharedPreferences.getInstance();
    var wrote = 0;
    for (final e in data.entries) {
      final k = '${e.key}';
      if (_skipKey(k)) continue;
      final item = e.value;
      if (item is! Map) continue;
      final v = item['v'];
      switch ('${item['t']}') {
        case 's':
          if (v is String) {
            await p.setString(k, v);
            wrote++;
          }
        case 'b':
          if (v is bool) {
            await p.setBool(k, v);
            wrote++;
          }
        case 'i':
          if (v is int) {
            await p.setInt(k, v);
            wrote++;
          }
        case 'd':
          if (v is num) {
            await p.setDouble(k, v.toDouble());
            wrote++;
          }
        case 'l':
          if (v is List) {
            await p.setStringList(k, v.map((x) => '$x').toList());
            wrote++;
          }
      }
    }
    return wrote > 0;
  } catch (_) {
    return false;
  }
}
