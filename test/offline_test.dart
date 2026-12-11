import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mywallet/core/api.dart';
import 'package:mywallet/core/offline_cache.dart';

void main() {
  test('reads come from the encrypted local copy when the server is unreachable', () async {
    final dir = await Directory.systemTemp.createTemp('mw');
    Hive.init(dir.path);
    final box = await Hive.openBox<String>('t', encryptionCipher: HiveAesCipher(Hive.generateSecureKey()));
    final api = Api.instance
      ..cache = OfflineCache.forBox(box)
      ..offline = false;
    final changes = <bool>[];
    api.onOfflineChanged = changes.add;

    var up = true;
    api.client = MockClient((req) async {
      if (!up) throw http.ClientException('no network');
      return http.Response(jsonEncode({'data': {'savings_total': 1000}}), 200);
    });

    expect((await api.get('/home'))['data']['savings_total'], 1000);
    expect(api.cache!.lastSync, isNotNull);

    up = false;
    expect((await api.get('/home'))['data']['savings_total'], 1000, reason: 'served from the saved copy');
    expect(api.offline, isTrue);
    await expectLater(api.get('/never-seen'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'NETWORK')));
    await expectLater(api.post('/savings', {}), throwsA(isA<ApiError>()));

    up = true;
    await api.get('/home');
    expect(api.offline, isFalse);
    expect(changes, [true, false]);

    // The file on disk is encrypted: the amount is not readable in clear.
    await box.close();
    final raw = File('${dir.path}/t.hive').readAsBytesSync();
    expect(utf8.decode(raw, allowMalformed: true).contains('savings_total'), isFalse);

    api.cache = null;
    api.onOfflineChanged = null;
  });
}
