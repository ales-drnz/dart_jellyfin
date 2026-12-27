library;

import 'dart:async';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

/// A server that changes while a request waits to be sent again must not
/// send it to the old one without its token: the old server refuses it, and
/// the app takes the 401 for a session that ended.
void main() {
  const credentials = JellyfinCredentials(
    client: 'a',
    device: 'b',
    deviceId: 'c',
    version: '1',
  );

  test('connect() during the wait before another attempt', () async {
    final sent = <http.BaseRequest>[];
    final client = JellyfinClient(
      credentials: credentials,
      retryPolicy: const JellyfinRetryPolicy(
        initialDelay: Duration(milliseconds: 1),
      ),
      httpClient: MockClient((req) async {
        sent.add(req);
        if (sent.length > 1) return http.Response('', 401);
        return http.Response('', 503, headers: {'retry-after': '1'});
      }),
    );
    client.connect('http://old:1');
    client.setSession(token: 'secret', userId: 'u');
    //p:client.setToken('secret');
    final answer = client.request<Object?>('/x');
    Timer(
      const Duration(milliseconds: 50),
      () => client.connect('http://new:1'),
    );
    final watch = Stopwatch()..start();
    await expectLater(
      answer,
      throwsA(
        isA<JellyfinException>().having((e) => e.statusCode, 'statusCode', 503),
      ),
    );
    expect(sent, hasLength(1));
    // One wait, not one more for each attempt left.
    expect(watch.elapsed, lessThan(const Duration(milliseconds: 1800)));
  });
}
