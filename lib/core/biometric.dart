import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import 'api.dart';

/// Fingerprint / Face ID sign-in and payment confirmation.
///
/// 1. Signed in, the user turns it on with the PIN: the API gives this phone a secret (once).
/// 2. The secret stays in the secure storage, it is only read after the fingerprint.
/// 3. Sign-in: fingerprint, then phone + device id + secret. The API returns a new secret each time.
/// 4. Transfers and withdrawals: fingerprint, then device id + secret instead of the PIN.
class Biometric {
  Biometric._();
  static final Biometric instance = Biometric._();

  static const _deviceKey = 'mw_bio_device';
  static const _enrolKey = 'mw_bio';

  final _secure = const FlutterSecureStorage();
  final _auth = LocalAuthentication();

  bool? _available;
  Map<String, dynamic>? _enrolment;
  bool _loaded = false;

  /// Name shown in the account's device list.
  static String get deviceName => switch (defaultTargetPlatform) {
        TargetPlatform.iOS => 'MyWallet iPhone',
        TargetPlatform.android => 'MyWallet Android',
        _ => 'MyWallet mobile',
      };

  /// True when the phone has a fingerprint or face sensor set up.
  Future<bool> available() async {
    if (kIsWeb) return false;
    if (_available != null) return _available!;
    try {
      final can = await _auth.canCheckBiometrics;
      final enrolled = can ? await _auth.getAvailableBiometrics() : const <BiometricType>[];
      _available = can && enrolled.isNotEmpty;
    } catch (_) {
      _available = false;
    }
    return _available!;
  }

  Future<String> deviceId() async {
    var id = await _read(_deviceKey);
    if (id == null || id.isEmpty) {
      final r = math.Random.secure();
      id = List<int>.generate(16, (_) => r.nextInt(256)).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      await _secure.write(key: _deviceKey, value: id);
    }
    return id;
  }

  /// The enrolment on this phone: {phone, secret, name}, or null.
  Future<Map<String, dynamic>?> enrolment() async {
    if (kIsWeb) return null;
    if (!_loaded) {
      final raw = await _read(_enrolKey);
      _enrolment = raw == null ? null : (jsonDecode(raw) as Map).cast<String, dynamic>();
      _loaded = true;
    }
    return _enrolment;
  }

  /// True when fingerprint is turned on for this phone number on this phone.
  Future<bool> enabledFor(String? msisdn) async {
    final e = await enrolment();
    return e != null && msisdn != null && e['phone'] == msisdn;
  }

  Future<void> _save(Map<String, dynamic>? e) async {
    _enrolment = e;
    _loaded = true;
    try {
      if (e == null) {
        await _secure.delete(key: _enrolKey);
      } else {
        await _secure.write(key: _enrolKey, value: jsonEncode(e));
      }
    } catch (_) {}
  }

  /// Shows the system fingerprint / face prompt.
  Future<bool> prompt(String reason) async {
    if (!await available()) return false;
    try {
      return await _auth.authenticate(localizedReason: reason, biometricOnly: true, persistAcrossBackgrounding: true);
    } catch (_) {
      return false;
    }
  }

  /// Turns it on for the signed-in user (needs the PIN).
  Future<void> enable({required String pin, required String msisdn, String? name}) async {
    final id = await deviceId();
    final res = await Api.instance.post('/me/biometric', {'pin': pin, 'device_id': id, 'device_name': deviceName});
    await _save({'phone': msisdn, 'secret': res['secret'], 'name': name});
  }

  /// Turns it off on this phone (and on the server when signed in).
  Future<void> disable({bool callApi = true}) async {
    if (callApi && Api.instance.token != null) {
      try {
        await Api.instance.delete('/me/biometric/${await deviceId()}');
      } catch (_) {}
    }
    await _save(null);
  }

  /// Signs in with the fingerprint. Returns the API answer {token, user, secret}.
  Future<Map<String, dynamic>> login(String reason) async {
    final e = await enrolment();
    if (e == null) throw ApiError(401, 'BIOMETRIC_INVALID', 'biometric');
    if (!await prompt(reason)) throw ApiError(0, 'CANCELLED', '');
    try {
      final res = (await Api.instance.post('/auth/biometric/login', {
        'phone': e['phone'],
        'device_id': await deviceId(),
        'secret': e['secret'],
        'device_name': deviceName,
      }) as Map)
          .cast<String, dynamic>();
      await _save({...e, 'secret': res['secret']});
      return res;
    } on ApiError catch (err) {
      // PIN reset or turned off elsewhere: forget it here too.
      if (err.code == 'BIOMETRIC_INVALID') await _save(null);
      rethrow;
    }
  }

  /// Proof for a transfer or withdrawal, after the fingerprint. Null if cancelled.
  Future<Map<String, String>?> proof(String reason) async {
    final e = await enrolment();
    if (e == null) return null;
    if (!await prompt(reason)) return null;
    return {'device_id': await deviceId(), 'biometric_secret': e['secret'] as String};
  }

  Future<String?> _read(String key) async {
    try {
      return await _secure.read(key: key);
    } catch (_) {
      return null;
    }
  }
}
