import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'offline_cache.dart';

/// Error from the API, read from the envelope {success:false, error:{code,message,details}}.
class ApiError implements Exception {
  ApiError(this.status, this.code, this.message, [Map<String, List<String>>? fields]) : fields = fields ?? const {};
  final int status;
  final String code;
  final String message;
  final Map<String, List<String>> fields;

  String? field(String k) {
    final v = fields[k];
    return (v == null || v.isEmpty) ? null : v.first;
  }

  @override
  String toString() => 'ApiError($status, $code, $message)';
}

/// Thin HTTP client: Bearer token, X-Locale header, JSON in/out.
class Api {
  Api._();
  static final Api instance = Api._();

  /// Replaceable in tests.
  http.Client client = http.Client();
  String? token;
  String locale = 'en';

  /// Called when an authenticated call returns 401 (expired session).
  void Function()? onUnauthorized;

  /// Last answers of reads, served when the server cannot be reached.
  OfflineCache? cache;

  /// True while the server cannot be reached. Changes are reported to [onOfflineChanged].
  bool offline = false;
  void Function(bool offline)? onOfflineChanged;

  void _setOffline(bool v) {
    if (offline == v) return;
    offline = v;
    onOfflineChanged?.call(v);
  }

  Map<String, String> _headers({bool json = false}) => {
        'Accept': 'application/json',
        'X-Locale': locale,
        // Free ngrok tunnels show an HTML warning page unless this header is sent.
        'ngrok-skip-browser-warning': '1',
        if (json) 'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Uri uri(String path) => Uri.parse(AppConfig.apiRoot + path);

  Future<dynamic> get(String path) => _send('GET', path);
  Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body ?? const {});
  Future<dynamic> patch(String path, Object body) => _send('PATCH', path, body);
  Future<dynamic> put(String path, Object body) => _send('PUT', path, body);
  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    http.Response res;
    try {
      final req = http.Request(method, uri(path))..headers.addAll(_headers(json: body != null));
      if (body != null) req.body = jsonEncode(body);
      res = await http.Response.fromStream(await client.send(req).timeout(const Duration(seconds: 30)));
    } catch (e) {
      if (e is ApiError) rethrow;
      _setOffline(true);
      // Offline: answer a read from the last copy, if there is one.
      final cached = method == 'GET' ? cache?.get(path) : null;
      if (cached != null) return jsonDecode(cached);
      throw ApiError(0, 'NETWORK', 'network');
    }
    _reached();
    final out = _handle(res, path);
    if (method == 'GET' && res.statusCode < 300) cache?.put(path, utf8.decode(res.bodyBytes));
    return out;
  }

  /// The server answered: we are online again.
  void _reached() {
    cache?.markSync();
    _setOffline(false);
  }

  dynamic _handle(http.Response res, String path) {
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (res.statusCode == 204 || res.body.isEmpty) return null;
      try {
        return jsonDecode(utf8.decode(res.bodyBytes));
      } catch (_) {
        throw ApiError(res.statusCode, 'BAD_RESPONSE', 'bad response');
      }
    }
    final err = toError(res.statusCode, res.bodyBytes);
    if (res.statusCode == 401 && token != null && !path.startsWith('/auth/') && err.code != 'BIOMETRIC_INVALID') onUnauthorized?.call();
    throw err;
  }

  static ApiError toError(int status, List<int> bytes) {
    Map<String, dynamic> b = {};
    try {
      final d = jsonDecode(utf8.decode(bytes));
      if (d is Map<String, dynamic>) b = d;
    } catch (_) {}
    final e = b['error'] is Map<String, dynamic> ? b['error'] as Map<String, dynamic> : b;
    final details = e['details'] is Map ? e['details'] as Map : const {};
    final rawFields = details['fields'] ?? b['errors'];
    final fields = <String, List<String>>{};
    if (rawFields is Map) {
      rawFields.forEach((k, v) {
        if (v is List) fields['$k'] = v.map((x) => '$x').toList();
        if (v is String) fields['$k'] = [v];
      });
    }
    final code = (e['code'] as String?) ?? (status == 422 ? 'VALIDATION_ERROR' : 'HTTP_$status');
    return ApiError(status, code, (e['message'] as String?) ?? 'HTTP $status', fields);
  }

  /// Downloads a file (receipt, statement) with the auth header. Returns bytes and file name.
  Future<(Uint8List, String)> download(String path, String fallbackName) async {
    http.Response res;
    try {
      res = await client.get(uri(path), headers: _headers()).timeout(const Duration(seconds: 60));
    } catch (_) {
      _setOffline(true);
      throw ApiError(0, 'NETWORK', 'network');
    }
    _reached();
    if (res.statusCode >= 300) throw toError(res.statusCode, res.bodyBytes);
    final cd = res.headers['content-disposition'] ?? '';
    final m = RegExp(r'''filename\*?=(?:UTF-8'')?"?([^";]+)"?''', caseSensitive: false).firstMatch(cd);
    final name = m != null ? Uri.decodeComponent(m.group(1)!) : fallbackName;
    return (res.bodyBytes, name);
  }

  /// Multipart upload (avatar).
  /// Works on web and mobile: sends bytes, not a file path.
  Future<dynamic> upload(String path, String field, Uint8List bytes, String filename) async {
    final req = http.MultipartRequest('POST', uri(path))
      ..headers.addAll(_headers())
      ..files.add(http.MultipartFile.fromBytes(field, bytes, filename: filename));
    http.Response res;
    try {
      res = await http.Response.fromStream(await client.send(req).timeout(const Duration(seconds: 60)));
    } catch (_) {
      _setOffline(true);
      throw ApiError(0, 'NETWORK', 'network');
    }
    _reached();
    return _handle(res, path);
  }

  /// Query string helper that skips empty values.
  static String qs(Map<String, Object?> params) {
    final p = <String, String>{};
    params.forEach((k, v) {
      if (v != null && '$v'.isNotEmpty) p[k] = '$v';
    });
    if (p.isEmpty) return '';
    return '?${Uri(queryParameters: p).query}';
  }

  /// The API may return storage URLs built on its own host (127.0.0.1); point them at the configured base.
  static String? fixUrl(String? url) {
    if (url == null || url.isEmpty) return null;
    final i = url.indexOf('/storage/');
    if (i < 0) return url;
    final base = AppConfig.apiBaseUrl.endsWith('/') ? AppConfig.apiBaseUrl.substring(0, AppConfig.apiBaseUrl.length - 1) : AppConfig.apiBaseUrl;
    return base + url.substring(i);
  }
}
