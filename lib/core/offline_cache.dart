import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

/// Encrypted local database (Hive, AES-256) holding the last answer of each read,
/// so the app can show balance, savings, history and profile without a connection.
/// The key lives in the phone's secure storage (Keystore / Keychain). Wiped on log out.
class OfflineCache {
  OfflineCache._(this._box);

  /// For tests: wrap an already opened box.
  factory OfflineCache.forBox(Box<String> box) => OfflineCache._(box);
  final Box<String> _box;

  static const _boxName = 'mw_offline';
  static const _keyName = 'mw_db_key';
  static const _syncKey = '_last_sync';
  static const _maxBytes = 300 * 1024;

  static Future<OfflineCache?> open(FlutterSecureStorage secure) async {
    try {
      await Hive.initFlutter();
      var k = await secure.read(key: _keyName);
      if (k == null) {
        k = base64Url.encode(Hive.generateSecureKey());
        await secure.write(key: _keyName, value: k);
      }
      final box = await Hive.openBox<String>(_boxName, encryptionCipher: HiveAesCipher(base64Url.decode(k)));
      return OfflineCache._(box);
    } catch (_) {
      // Unreadable (key lost after a reinstall): start from an empty database.
      try {
        await Hive.deleteBoxFromDisk(_boxName);
        await secure.delete(key: _keyName);
        return await open(secure);
      } catch (_) {
        return null;
      }
    }
  }

  /// Reads that must always be fresh (live MoMo name lookup) are not kept.
  static bool cacheable(String path) => !path.startsWith('/transfers/recipient?') && !path.startsWith('/auth/');

  void put(String path, String body) {
    if (!cacheable(path) || body.length > _maxBytes) return;
    _box.put('r:$path', body);
  }

  String? get(String path) => _box.get('r:$path');

  /// Where a downloaded receipt was saved, to open it again offline.
  void putFile(String path, String file) => _box.put('f:$path', file);
  String? file(String path) => _box.get('f:$path');

  DateTime? get lastSync {
    final v = _box.get(_syncKey);
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(int.parse(v));
  }

  void markSync() => _box.put(_syncKey, '${DateTime.now().millisecondsSinceEpoch}');

  /// Forget everything (log out).
  Future<void> clear() async {
    await _box.clear();
    await _box.compact();
  }
}
