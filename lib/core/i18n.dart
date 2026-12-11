import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'api.dart';

/// Same EN/FR dictionaries as the web app (assets/i18n/*.json). English is the default.
class I18n {
  I18n._(this.locale, this._dict);
  final String locale;
  final Map<String, dynamic> _dict;

  static final Map<String, Map<String, dynamic>> _cache = {};

  static Future<void> preload() async {
    // Date names (months, days) for en_GB and fr_FR used by Fmt.
    await initializeDateFormatting();
    for (final l in ['en', 'fr']) {
      final dict = jsonDecode(await rootBundle.loadString('assets/i18n/$l.json')) as Map<String, dynamic>;
      _overrides[l]?.forEach((key, value) => _put(dict, key, value));
      _cache[l] = dict;
    }
  }

  /// Texts added after a store release. Assets can't ship in a Shorebird patch,
  /// so new or changed strings live here (dotted keys) until the next release,
  /// when they can move into assets/i18n/*.json.
  static const Map<String, Map<String, String>> _overrides = {
    'fr': {
      'transfer.recents': 'Contacts récents',
      'mobile.scroll': 'Faites défiler',
      'mobile.contacts': 'Contacts',
      'mobile.feeMyWallet': 'Frais MyWallet',
      'mobile.totalDebited': 'Total débité',
      'mobile.change': 'Changer',
      'mobile.enterPin': 'Entrez votre code secret',
      'mobile.fingerprint': 'Empreinte',
    },
    'en': {
      'transfer.recents': 'Recent contacts',
      'mobile.scroll': 'Scroll',
      'mobile.contacts': 'Contacts',
      'mobile.feeMyWallet': 'MyWallet fee',
      'mobile.totalDebited': 'Total debited',
      'mobile.change': 'Change',
      'mobile.enterPin': 'Enter your secret code',
      'mobile.fingerprint': 'Fingerprint',
    },
  };

  static void _put(Map<String, dynamic> dict, String key, String value) {
    final parts = key.split('.');
    var cur = dict;
    for (final part in parts.take(parts.length - 1)) {
      final next = cur[part];
      if (next is Map<String, dynamic>) {
        cur = next;
      } else {
        final created = <String, dynamic>{};
        cur[part] = created;
        cur = created;
      }
    }
    cur[parts.last] = value;
  }

  static I18n of(String locale) => I18n._(locale, _cache[locale] ?? _cache['en'] ?? const {});

  String t(String key, [Map<String, Object?> vars = const {}]) {
    dynamic cur = _dict;
    for (final part in key.split('.')) {
      if (cur is Map && cur.containsKey(part)) {
        cur = cur[part];
      } else {
        return key;
      }
    }
    if (cur is! String) return key;
    var s = cur;
    vars.forEach((k, v) => s = s.replaceAll('{$k}', '${v ?? ''}'));
    return s;
  }

  bool has(String key) => t(key) != key;

  /// Friendly message for an error: known codes are translated, else the server's own (already localized) message.
  String errorMessage(Object e) {
    if (e is ApiError) {
      if (e.code == 'NETWORK') return t('common.networkError');
      if (has('errors.${e.code}')) return t('errors.${e.code}');
      if (e.status == 401) return t('common.sessionExpired');
      if (e.message.isNotEmpty && !e.message.startsWith('HTTP')) {
        final first = e.fields.values.where((v) => v.isNotEmpty).map((v) => v.first).firstOrNull;
        return first ?? e.message;
      }
    }
    return t('common.unknownError');
  }
}
