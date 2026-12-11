import 'dart:async';

import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'i18n.dart';
import 'models.dart';
import 'offline_cache.dart';

/// App-wide state: session, language, theme, balance privacy.
class AppState extends ChangeNotifier {
  static const _tokenKey = 'mw_token';
  static const _localeKey = 'mw_locale';
  static const _themeKey = 'mw_theme';
  static const visibleFor = Duration(minutes: 5);

  final _secure = const FlutterSecureStorage();
  late SharedPreferences _prefs;

  bool ready = false;
  User? user;
  String locale = 'en';
  String theme = 'system'; // light | dark | system
  bool sessionExpired = false;

  /// True while the server cannot be reached. The app then shows the last saved data.
  bool offline = false;

  /// Nothing saved and no server at start-up: the broken piggy screen with a retry.
  bool get unreachable => offline && user == null && Api.instance.token != null;

  /// When the data on screen was last fetched from the server.
  DateTime? get lastSync => Api.instance.cache?.lastSync;

  Timer? _reconnect;
  static const _pinHashKey = 'mw_pin_h';
  int _offlinePinFails = 0;

  /// Amounts stay masked until the secret code is typed; then visible for 5 minutes.
  DateTime _revealedUntil = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _revealTimer;

  /// Bumped after any operation so that open screens reload their data.
  int dataVersion = 0;

  /// Unread notifications (bell badge).
  int unread = 0;
  Timer? _unreadTimer;

  Future<void> refreshUnread() async {
    if (Api.instance.token == null) return;
    try {
      final r = await Api.instance.get('/notifications/unread-count');
      setUnread(((r as Map)['unread_count'] as num?)?.toInt() ?? unread);
    } catch (_) {}
  }

  void setUnread(int n) {
    if (n == unread) return;
    unread = n;
    notifyListeners();
  }

  /// Checks the bell every minute while signed in.
  void _watchUnread() {
    _unreadTimer?.cancel();
    refreshUnread();
    _unreadTimer = Timer.periodic(const Duration(seconds: 60), (_) => refreshUnread());
  }

  I18n get i18n => I18n.of(locale);
  String t(String key, [Map<String, Object?> vars = const {}]) => i18n.t(key, vars);

  ThemeMode get themeMode => theme == 'dark'
      ? ThemeMode.dark
      : theme == 'light'
          ? ThemeMode.light
          : ThemeMode.system;

  bool get revealed => DateTime.now().isBefore(_revealedUntil);

  Future<void> retryStart() async {
    ready = false;
    notifyListeners();
    try {
      await refreshUser();
    } catch (e) {
      if (e is ApiError && e.status == 401) {
        await _clearSession();
      } else {
        offline = true;
      }
    }
    ready = true;
    notifyListeners();
  }

  /// Last account used on this device ("Bon retour, Raoul"): phone (237…) and first name.
  String? lastPhone;
  String? lastName;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    lastPhone = _prefs.getString('mw_last_phone');
    lastName = _prefs.getString('mw_last_name');
    locale = _prefs.getString(_localeKey) == 'fr' ? 'fr' : 'en';
    theme = _prefs.getString(_themeKey) ?? 'system';
    Api.instance.locale = locale;
    Api.instance.cache = await OfflineCache.open(_secure);
    Api.instance.onOfflineChanged = _onOfflineChanged;
    Api.instance.onUnauthorized = () {
      _clearSession();
      sessionExpired = true;
      notifyListeners();
    };
    String? token;
    try {
      token = await _secure.read(key: _tokenKey);
    } catch (_) {}
    if (token != null) {
      Api.instance.token = token;
      try {
        await refreshUser();
      } catch (e) {
        if (e is ApiError && e.status == 401) {
          await _clearSession();
        }
        // Otherwise: no server and nothing saved yet. [unreachable] shows the retry screen.
      }
    }
    // Let the logo loader breathe a moment, like the web app's start-up.
    await Future<void>.delayed(const Duration(milliseconds: 900));
    ready = true;
    notifyListeners();
  }

  Future<void> refreshUser() async {
    final res = await Api.instance.get('/me');
    user = User(dataOf(res));
    if (_unreadTimer == null) _watchUnread();
    notifyListeners();
  }

  void setUser(User u) {
    user = u;
    notifyListeners();
  }

  Future<void> signIn(String token, User u) async {
    Api.instance.token = token;
    await _secure.write(key: _tokenKey, value: token);
    user = u;
    if (u.phone.isNotEmpty) {
      lastPhone = u.phone;
      lastName = u.firstName;
      SharedPreferences.getInstance().then((p) {
        p.setString('mw_last_phone', u.phone);
        p.setString('mw_last_name', u.firstName);
      }).catchError((_) {});
    }
    sessionExpired = false;
    _watchUnread();
    // Keep the account's language in step with the one chosen in the app.
    if (u.locale != null && u.locale != locale) {
      Api.instance.patch('/me', {'locale': locale}).catchError((_) => null);
    }
    notifyListeners();
  }

  Future<void> signOut({bool callApi = true}) async {
    if (callApi && Api.instance.token != null) {
      try {
        await Api.instance.post('/auth/logout');
      } catch (_) {}
    }
    await _clearSession();
    await Api.instance.cache?.clear();
    try {
      await _secure.delete(key: _pinHashKey);
    } catch (_) {}
    offline = false;
    _reconnect?.cancel();
    notifyListeners();
  }

  void _onOfflineChanged(bool off) {
    offline = off;
    _reconnect?.cancel();
    if (off) {
      // Try again every 10 s; the first answer brings the app back online.
      _reconnect = Timer.periodic(const Duration(seconds: 10), (_) {
        if (Api.instance.token == null) return;
        Api.instance.get('/me').then((r) {
          user = User(dataOf(r));
        }).catchError((_) {});
      });
    } else {
      // Back online: reload the open screens with fresh data.
      dataVersion++;
    }
    notifyListeners();
  }

  Future<void> _clearSession({bool keepToken = false}) async {
    if (!keepToken) {
      Api.instance.token = null;
      try {
        await _secure.delete(key: _tokenKey);
      } catch (_) {}
    }
    user = null;
    unread = 0;
    _unreadTimer?.cancel();
    _unreadTimer = null;
    hideBalance(notify: false);
  }

  void setLocale(String l) {
    locale = l;
    Api.instance.locale = l;
    _prefs.setString(_localeKey, l);
    notifyListeners();
  }

  void setTheme(String t) {
    theme = t;
    _prefs.setString(_themeKey, t);
    notifyListeners();
  }

  void toggleTheme(bool currentlyDark) => setTheme(currentlyDark ? 'light' : 'dark');

  /// Checks the secret code with the API, then shows amounts for 5 minutes.
  Future<void> revealBalance(String pin) async {
    try {
      await Api.instance.post('/me/pin/verify', {'pin': pin});
      _offlinePinFails = 0;
      await _savePinHash(pin);
    } on ApiError catch (e) {
      if (e.code != 'NETWORK') rethrow;
      // No connection: check against the last code the server accepted.
      await _verifyPinOffline(pin);
    }
    _revealedUntil = DateTime.now().add(visibleFor);
    _revealTimer?.cancel();
    _revealTimer = Timer(visibleFor, notifyListeners);
    notifyListeners();
  }

  // The secret code is checked by the server. To show the saved balance without a connection,
  // the app keeps a salted hash of the last code the server accepted, never the code itself.
  String _hash(String salt, String pin) => sha256.convert(utf8.encode('$salt|${user?.id}|$pin')).toString();

  Future<void> _savePinHash(String pin) async {
    final r = math.Random.secure();
    final salt = base64Url.encode(List<int>.generate(16, (_) => r.nextInt(256)));
    try {
      await _secure.write(key: _pinHashKey, value: '$salt:${_hash(salt, pin)}');
    } catch (_) {}
  }

  Future<void> _verifyPinOffline(String pin) async {
    String? saved;
    try {
      saved = await _secure.read(key: _pinHashKey);
    } catch (_) {}
    // No saved code, or too many tries: the server must check it.
    if (saved == null || !saved.contains(':') || _offlinePinFails >= 5) throw ApiError(0, 'NETWORK', 'network');
    final i = saved.indexOf(':');
    if (_hash(saved.substring(0, i), pin) != saved.substring(i + 1)) {
      _offlinePinFails++;
      throw ApiError(422, 'INVALID_PIN', t('errors.INVALID_PIN'));
    }
    _offlinePinFails = 0;
  }

  /// Shows amounts after a fingerprint check done on the phone.
  void revealTrusted() {
    _revealedUntil = DateTime.now().add(visibleFor);
    _revealTimer?.cancel();
    _revealTimer = Timer(visibleFor, notifyListeners);
    notifyListeners();
  }

  void hideBalance({bool notify = true}) {
    _revealedUntil = DateTime.fromMillisecondsSinceEpoch(0);
    _revealTimer?.cancel();
    if (notify) notifyListeners();
  }

  String mask(String formatted) => revealed ? formatted : '• • • • •';

  void bump() {
    dataVersion++;
    notifyListeners();
  }
}
