import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/token_store.dart';

void main() {
  late HttpServer server;
  late Api api;
  var hits = 0;
  var failures = 0;

  setUp(() async {
    hits = 0;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) {
      hits++;
      r.response.statusCode = hits <= failures ? 503 : 200;
      r.response.write('{"ok":true}');
      r.response.close();
    });
    api = Api('http://127.0.0.1:${server.port}/v1', TokenStore())..retryDelays = const [Duration.zero, Duration.zero];
  });
  tearDown(() => server.close(force: true));

  test('a read is retried while the server restarts', () async {
    failures = 2;
    expect(await api.get('x'), {'ok': true});
    expect(hits, 3);
  });

  test('gives up after the last retry', () async {
    failures = 99;
    await expectLater(api.get('x'), throwsA(isA<ApiException>()));
    expect(hits, 3);
  });

  test('a write is retried only with an idempotency key', () async {
    failures = 1;
    await expectLater(api.send('POST', 'x'), throwsA(isA<ApiException>()));
    expect(hits, 1);
    hits = 0;
    expect(await api.send('POST', 'x', key: 'k'), {'ok': true});
    expect(hits, 2);
  });

  test('no connection still ends as offline', () async {
    await server.close(force: true);
    await expectLater(api.get('x'), throwsA(isA<OfflineException>()));
  });
}
