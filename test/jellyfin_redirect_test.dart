// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

// Redirects on the default `dart:io` client, against real local servers:
// `dart:io` drops `Authorization` on the way to another origin, identity
// included, and copies any other header there, so the connection follows
// redirects itself and picks the headers of every hop.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_jellyfin/io.dart';
import 'package:dart_jellyfin/src/jellyfin_connection.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

const _token = 'server-token';

const _credentials = JellyfinCredentials(
  client: 'c',
  device: 'd',
  deviceId: 'device-1',
  version: '1',
);

/// The token inside an `Authorization: MediaBrowser …` header, if any.
String? _tokenOf(HttpHeaders headers) => RegExp(
  'Token="([^"]*)"',
).firstMatch(headers.value('authorization') ?? '')?.group(1);

/// What one request looked like to the server that got it.
typedef _Seen = ({
  String method,
  String path,
  String query,
  HttpHeaders headers,
  int body,
});

void main() {
  late HttpServer server;
  late HttpServer third;
  late List<_Seen> atServer;
  late List<_Seen> atThird;
  late JellyfinClient client;

  String thirdUrl(String path) => 'http://localhost:${third.port}$path';
  String serverUrl(String path) => 'http://127.0.0.1:${server.port}$path';

  Future<void> answer(HttpRequest req, List<_Seen> log) async {
    final body = await req.fold<int>(0, (n, chunk) => n + chunk.length);
    log.add((
      method: req.method,
      path: req.uri.path,
      query: req.uri.query,
      headers: req.headers,
      body: body,
    ));
    final res = req.response;
    final path = req.uri.path;
    final to = req.uri.queryParameters['to'];
    if (path.startsWith('/redirect/')) {
      res.statusCode = int.parse(path.split('/')[2]);
      if (to != null) res.headers.set('location', to);
      res.write('moved');
    } else if (path.startsWith('/chain/')) {
      final left = int.parse(path.split('/')[2]);
      if (left > 0) {
        res.statusCode = 302;
        res.headers.set('location', '/chain/${left - 1}');
      } else {
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode({'landed': 'chain'}));
      }
    } else if (path == '/loop') {
      res.statusCode = 302;
      res.headers.set('location', '/loop');
    } else {
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode({'landed': path, 'method': req.method}));
    }
    await res.close();
  }

  setUp(() async {
    atServer = [];
    atThird = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) => answer(req, atServer));
    // Another origin twice over: another port, reached under another name.
    third = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    third.listen((req) => answer(req, atThird));
    client = JellyfinClient(credentials: _credentials, baseUrl: serverUrl(''))
      ..setSession(token: _token, userId: 'user-1');
  });

  tearDown(() async {
    client.close();
    await server.close(force: true);
    await third.close(force: true);
  });

  String redirect(int status, String to) =>
      '/redirect/$status?to=${Uri.encodeQueryComponent(to)}';

  group('a redirect to another host', () {
    for (final status in [301, 302, 303, 307, 308]) {
      test('$status: followed, without the token', () async {
        final res = await client.request<Map<String, Object?>>(
          redirect(status, thirdUrl('/landed')),
        );

        expect(res.data, {'landed': '/landed', 'method': 'GET'});
        expect(_tokenOf(atServer.single.headers), _token);
        final hop = atThird.single;
        expect(_tokenOf(hop.headers), isNull);
        // The identity still goes, as it does on a direct request there.
        expect(
          hop.headers.value('authorization'),
          contains('DeviceId="device-1"'),
        );
        expect(hop.headers.value('accept'), 'application/json');
      });
    }

    test('another port of the same host is another host', () async {
      await client.request<Object>(
        redirect(302, 'http://127.0.0.1:${third.port}/landed'),
      );

      expect(_tokenOf(atThird.single.headers), isNull);
    });

    test('a POST answered 303 becomes a GET there, without the token '
        'or the body', () async {
      final res = await client.request<Map<String, Object?>>(
        redirect(303, thirdUrl('/landed')),
        method: 'POST',
        data: {'a': 1},
      );

      expect(res.data, {'landed': '/landed', 'method': 'GET'});
      expect(atServer.single.body, greaterThan(0));
      final hop = atThird.single;
      expect(hop.method, 'GET');
      expect(hop.body, 0);
      expect(_tokenOf(hop.headers), isNull);
    });

    test('requestBytes', () async {
      final res = await client.requestBytes(
        redirect(302, thirdUrl('/landed')),
        absoluteUrl: false,
      );

      expect(utf8.decode(res.data!), contains('landed'));
      expect(_tokenOf(atThird.single.headers), isNull);
    });

    test('requestStream', () async {
      final res = await client.requestStream(
        redirect(302, thirdUrl('/landed')),
        absoluteUrl: false,
      );

      expect(await utf8.decodeStream(res.stream), contains('landed'));
      expect(_tokenOf(atThird.single.headers), isNull);
    });

    test('downloadToFile', () async {
      final dir = await Directory.systemTemp.createTemp('redirect_test');
      addTearDown(() => dir.delete(recursive: true));

      await client.downloadToFile(
        serverUrl(redirect(302, thirdUrl('/landed'))),
        '${dir.path}/file',
      );

      expect(File('${dir.path}/file').readAsStringSync(), contains('landed'));
      expect(_tokenOf(atThird.single.headers), isNull);
    });

    test('a signed URL: the ApiKey of its query stays with the server, in '
        'no query and no Referer there', () async {
      // The shape of items.downloadUrl(), which a player or downloadToFile
      // is handed: the token is in the query, not in a header.
      final signed = serverUrl(
        '${redirect(302, thirdUrl('/landed'))}&ApiKey=$_token',
      );

      final res = await client.requestBytes(signed);

      expect(utf8.decode(res.data!), contains('landed'));
      expect(atServer.single.query, contains('ApiKey=$_token'));
      final hop = atThird.single;
      expect(hop.query, isEmpty);
      expect(hop.headers.value('referer'), isNull);
      expect(_tokenOf(hop.headers), isNull);
      var named = false;
      hop.headers.forEach((_, values) {
        named = named || values.any((v) => v.contains(_token));
      });
      expect(named, isFalse);
    });

    test('a legacy token header and a Cookie named in the extra headers '
        'stay behind; other extra headers go on', () async {
      await client.request<Object>(
        redirect(302, thirdUrl('/landed')),
        extraHeaders: const {
          'X-Emby-Token': 'secret',
          'Cookie': 'session=secret',
          'Accept-Language': 'it',
        },
      );

      expect(atServer.single.headers.value('x-emby-token'), 'secret');
      final hop = atThird.single.headers;
      expect(hop.value('x-emby-token'), isNull);
      expect(hop.value('cookie'), isNull);
      expect(hop.value('accept-language'), 'it');
    });

    test('an Authorization named in the extra headers stays behind: the '
        'other host gets the identity alone', () async {
      await client.request<Object>(
        redirect(302, thirdUrl('/landed')),
        extraHeaders: const {'Authorization': 'Bearer secret'},
      );

      expect(atServer.single.headers.value('authorization'), 'Bearer secret');
      final hop = atThird.single.headers.value('authorization');
      expect(hop, startsWith('MediaBrowser '));
      expect(hop, isNot(contains('Token=')));
      expect(hop, isNot(contains('secret')));
    });

    for (final name in [
      'X-Emby-Authorization',
      'X-Emby-Token',
      'X-MediaBrowser-Token',
      'Proxy-Authorization',
      'Cookie',
    ]) {
      test('$name, named in the extra headers, stays behind', () async {
        await client.request<Object>(
          redirect(302, thirdUrl('/landed')),
          extraHeaders: {name: 'secret'},
        );
        expect(atServer.single.headers.value(name), 'secret');
        expect(atThird.single.headers.value(name), isNull);
      });
    }

    test('a request sent without the header stays without it', () async {
      await client.request<Object>(
        redirect(302, thirdUrl('/landed')),
        extraHeaders: const {'Authorization': ''},
      );

      expect(atServer.single.headers.value('authorization'), isNull);
      expect(atThird.single.headers.value('authorization'), isNull);
    });

    test('and back: the token is not picked up again at the server', () async {
      // server → third → server: the last hop was chosen by the third
      // host, which must not be able to aim the token at a path.
      await client.request<Object>(
        redirect(302, thirdUrl(redirect(302, serverUrl('/library/sections')))),
      );

      expect(atServer, hasLength(2));
      expect(_tokenOf(atServer.first.headers), _token);
      expect(atServer.last.path, '/library/sections');
      expect(_tokenOf(atServer.last.headers), isNull);
    });

    test('a full URL to another host that redirects to the server does '
        'not get the token there', () async {
      await client.request<Object>(
        thirdUrl(redirect(302, serverUrl('/library/sections'))),
        absoluteUrl: true,
      );

      expect(_tokenOf(atThird.single.headers), isNull);
      expect(_tokenOf(atServer.single.headers), isNull);
    });
  });

  group('a redirect within the server', () {
    test('keeps the token and the extra headers', () async {
      final res = await client.request<Map<String, Object?>>(
        redirect(302, '/landed'),
        extraHeaders: const {'X-Emby-Token': 'own'},
      );

      expect(res.data, {'landed': '/landed', 'method': 'GET'});
      expect(atServer, hasLength(2));
      expect(_tokenOf(atServer.last.headers), _token);
      expect(atServer.last.headers.value('x-emby-token'), 'own');
      expect(atThird, isEmpty);
    });

    test('a relative location resolves against the redirecting URL; the '
        'response names the URL that was asked for', () async {
      final res = await client.request<Object>(
        '/redirect/302?to=..%2Flanded%3Fx%3D1',
      );

      expect(atServer.last.path, '/landed');
      expect(res.uri.path, '/redirect/302');
    });

    test('five redirects are followed, a sixth is not', () async {
      final res = await client.request<Object>('/chain/5');
      expect(res.data, {'landed': 'chain'});

      await expectLater(
        client.request<Object>('/chain/6'),
        throwsA(
          isA<JellyfinException>()
              .having((e) => e.message, 'message', contains('limit'))
              .having((e) => e.statusCode, 'statusCode', 302)
              .having((e) => e.type, 'type', JellyfinErrorType.unknown),
        ),
      );
    });

    test('a loop is an error, not retried as a lost connection', () async {
      await expectLater(
        client.request<Object>('/loop'),
        throwsA(
          isA<JellyfinException>()
              .having((e) => e.message, 'message', contains('loop'))
              .having((e) => e.type, 'type', JellyfinErrorType.unknown),
        ),
      );
    });

    test('a redirect without a location is the status it is', () async {
      await expectLater(
        client.request<Object>('/redirect/302'),
        throwsA(
          isA<JellyfinException>().having(
            (e) => e.statusCode,
            'statusCode',
            302,
          ),
        ),
      );
    });

    test('a location that is not a URL, or not http, is an error', () async {
      for (final to in ['http://[::bad', 'file:///etc/passwd']) {
        await expectLater(
          client.request<Object>(redirect(302, to)),
          throwsA(
            isA<JellyfinException>()
                .having((e) => e.statusCode, 'statusCode', 302)
                .having((e) => e.type, 'type', JellyfinErrorType.unknown),
          ),
          reason: to,
        );
      }
    });

    test(
      'the error names where it leads, port included, not its query',
      () async {
        final e = await client
            .request<Object>(
              redirect(307, thirdUrl('/landed?secret=hunter2')),
              method: 'POST',
            )
            .then<JellyfinException?>(
              (_) => null,
              onError: (Object e) => e as JellyfinException,
            );
        final third = Uri.parse(thirdUrl('/landed'));
        expect(e!.message, contains('$third'));
        expect(third.hasPort, isTrue);
        expect(e.message, isNot(contains('hunter2')));
      },
    );

    for (final method in ['POST', 'PUT', 'DELETE']) {
      test('$method is not replayed on a 302 or a 307', () async {
        for (final status in [302, 307]) {
          atServer.clear();
          await expectLater(
            client.request<Object>(
              redirect(status, thirdUrl('/landed')),
              method: method,
            ),
            throwsA(
              isA<JellyfinException>().having(
                (e) => e.statusCode,
                'statusCode',
                status,
              ),
            ),
          );
          expect(atServer, hasLength(1));
          expect(atThird, isEmpty);
        }
      });
    }
  });

  group('which redirects keep the credentials', () {
    late JellyfinConnection http_;
    setUp(() {
      http_ = JellyfinConnection(
        credentials: _credentials,
        baseUrl: 'https://media.example:8920',
      )..token = _token;
    });
    tearDown(() => http_.close());

    bool keeps(String from, String to) =>
        http_.keepsCredentialsOnRedirect(Uri.parse(from), Uri.parse(to));

    test('the same origin', () {
      expect(keeps('https://cdn.example/a', 'https://cdn.example/b'), isTrue);
    });

    test('the server to itself, also from http up to https', () {
      const host = 'media.example:8920';
      expect(keeps('http://$host/a', 'https://$host/a'), isTrue);
      expect(keeps('https://$host/a', 'http://$host/a'), isFalse);
      expect(keeps('https://$host/a', 'https://192.168.1.5:8920/a'), isFalse);
      expect(
        keeps('https://$host/a', 'https://media.example/a'),
        isFalse,
        reason: 'another port',
      );
      expect(
        keeps('https://$host/a', 'https://media.example.evil.test:8920/a'),
        isFalse,
      );
    });

    test('never between two other hosts', () {
      expect(keeps('https://a.example/a', 'https://b.example/a'), isFalse);
      expect(
        keeps('https://a.example/a', 'https://media.example:8920/a'),
        isFalse,
      );
    });
  });

  test('a client handed to JellyfinClient is told not to follow redirects, '
      'so that the connection does', () async {
    final seen = <http.BaseRequest>[];
    final custom = _Recording(seen);
    final c = JellyfinClient(
      credentials: _credentials,
      baseUrl: 'http://pms.test:8096',
      httpClient: custom,
    )..setSession(token: _token, userId: 'user-1');
    addTearDown(c.close);

    await c.request<Object>('/redirect');

    expect(seen, hasLength(2));
    expect(seen.every((r) => !r.followRedirects), isTrue);
    expect(seen.first.headers['Authorization'], contains('Token="$_token"'));
    expect(seen.last.url.host, 'cdn.example');
    expect(seen.last.headers['Authorization'], isNot(contains('Token=')));
  });
}

/// An `http.Client` that answers a redirect to another host, then `{}`.
final class _Recording extends http.BaseClient {
  final List<http.BaseRequest> seen;
  _Recording(this.seen);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    seen.add(request);
    await request.finalize().drain<void>();
    return request.url.host == 'pms.test'
        ? http.StreamedResponse(
            const Stream.empty(),
            302,
            headers: {'location': 'https://cdn.example/poster.jpg'},
          )
        : http.StreamedResponse(
            Stream.value(utf8.encode('{}')),
            200,
            headers: {'content-type': 'application/json'},
          );
  }
}
