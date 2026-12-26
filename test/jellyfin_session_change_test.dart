// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// A change of user while a request is under way: a request that would
/// have to be sent again fails with its own error, and never comes back
/// with the answer meant for the next user.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_jellyfin/io.dart';
import 'package:dart_jellyfin/src/jellyfin_connection.dart';
import 'package:test/test.dart';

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

void main() {
  late HttpServer server;
  late JellyfinConnection connection;

  /// The token and the request line of every request, as it arrived.
  late List<String> seen;

  /// Answers one request; the default says whose token it came with.
  late Future<void> Function(HttpRequest request, String? token) respond;

  Future<void> sayWho(HttpRequest request, String? token) async {
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode({'user': token}));
    await request.response.close();
  }

  Future<void> status(HttpRequest request, int code) async {
    request.response.statusCode = code;
    await request.response.close();
  }

  setUp(() async {
    seen = [];
    respond = sayWho;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final token = _tokenOf(request.headers);
      seen.add('$token ${request.uri.path}');
      await respond(request, token);
    });
    connection =
        JellyfinConnection(
            credentials: _credentials,
            retryPolicy: const JellyfinRetryPolicy(
              initialDelay: Duration(milliseconds: 1),
            ),
          )
          ..baseUrl = 'http://127.0.0.1:${server.port}'
          ..token = 'alice';
  });

  tearDown(() async {
    connection.close();
    await server.close(force: true);
  });

  Matcher failsWith(int status) => throwsA(
    isA<JellyfinException>().having((e) => e.statusCode, 'statusCode', status),
  );

  group('the retry policy', () {
    test('does not repeat a request as the next user', () async {
      respond = (request, token) async {
        connection.token = 'bob';
        respond = sayWho;
        await status(request, 503);
      };
      await expectLater(connection.request<Object>('/me'), failsWith(503));
      expect(seen, ['alice /me']);
    });

    test('nor when the user changes during the wait', () async {
      final slow =
          JellyfinConnection(
              credentials: _credentials,
              retryPolicy: const JellyfinRetryPolicy(),
            )
            ..baseUrl = connection.baseUrl
            ..token = 'alice';
      addTearDown(slow.close);
      respond = (request, token) async {
        respond = sayWho;
        request.response.headers.set('retry-after', '1');
        await status(request, 503);
        Timer(const Duration(milliseconds: 200), () => slow.token = 'bob');
      };
      await expectLater(slow.request<Object>('/me'), failsWith(503));
      expect(seen, ['alice /me']);
    });

    test('nor when the first user is back by then', () async {
      respond = (request, token) async {
        connection
          ..token = 'bob'
          ..token = 'alice';
        respond = sayWho;
        await status(request, 503);
      };
      await expectLater(connection.request<Object>('/me'), failsWith(503));
      expect(seen, ['alice /me']);
    });

    test('nor after a lost connection', () async {
      respond = (request, token) async {
        connection.token = 'bob';
        respond = sayWho;
        final socket = await request.response.detachSocket(writeHeaders: false);
        socket.destroy();
      };
      await expectLater(
        connection.request<Object>('/me'),
        throwsA(
          isA<JellyfinException>().having(
            (e) => e.type,
            'type',
            JellyfinErrorType.connection,
          ),
        ),
      );
      expect(seen, ['alice /me']);
    });

    test('repeats it when the same token is set again', () async {
      respond = (request, token) async {
        connection.token = 'alice';
        respond = sayWho;
        await status(request, 503);
      };
      final res = await connection.request<Object>('/me');
      expect(res.data, {'user': 'alice'});
      expect(seen, ['alice /me', 'alice /me']);
    });

    test('nor when only the user id changes; the same id again changes '
        'nothing', () async {
      connection.userId = 'alice-id';
      respond = (request, token) async {
        connection.userId = 'alice-id';
        respond = (request, token) async {
          connection.userId = 'bob-id';
          respond = sayWho;
          await status(request, 503);
        };
        await status(request, 503);
      };
      await expectLater(connection.request<Object>('/me'), failsWith(503));
      expect(seen, ['alice /me', 'alice /me']);
    });

    test('requestStream', () async {
      respond = (request, token) async {
        connection.token = 'bob';
        respond = sayWho;
        await status(request, 503);
      };
      await expectLater(
        connection.requestStream('/me', absoluteUrl: false),
        failsWith(503),
      );
      expect(seen, ['alice /me']);
    });

    test('downloadToFile', () async {
      final dir = await Directory.systemTemp.createTemp('session_change');
      addTearDown(() => dir.delete(recursive: true));
      final client = JellyfinClient(
        credentials: _credentials,
        retryPolicy: const JellyfinRetryPolicy(
          initialDelay: Duration(milliseconds: 1),
        ),
      )..connect(connection.baseUrl!);
      addTearDown(client.close);
      void signIn(String who) =>
          client.setSession(token: who, userId: '$who-id');
      signIn('alice');
      respond = (request, token) async {
        signIn('bob');
        respond = sayWho;
        await status(request, 503);
      };
      await expectLater(
        client.downloadToFile('/me', '${dir.path}/me', absoluteUrl: false),
        failsWith(503),
      );
      expect(seen, ['alice /me']);
      expect(dir.listSync(), isEmpty);
    });

    test('a GET two callers share fails for both; the next user\'s own GET '
        'goes out', () async {
      final arrived = Completer<void>();
      final go = Completer<void>();
      respond = (request, token) async {
        respond = sayWho;
        arrived.complete();
        await go.future;
        await status(request, 503);
      };
      final first = connection.request<Object>('/me');
      final second = connection.request<Object>('/me');
      final both = Future.wait([
        expectLater(first, failsWith(503)),
        expectLater(second, failsWith(503)),
      ]);
      await arrived.future;
      connection.token = 'bob';
      expect((await connection.request<Object>('/me')).data, {'user': 'bob'});
      go.complete();
      await both;
      expect(seen, ['alice /me', 'bob /me']);
    });

    test('a GET asked for by a user who signs in again does not join the '
        'one from before', () async {
      final arrived = Completer<void>();
      final go = Completer<void>();
      respond = (request, token) async {
        respond = sayWho;
        arrived.complete();
        await go.future;
        await status(request, 503);
      };
      final before = expectLater(
        connection.request<Object>('/me'),
        failsWith(503),
      );
      await arrived.future;
      connection
        ..token = 'bob'
        ..token = 'alice';
      final after = connection.request<Object>('/me');
      go.complete();
      await before;
      expect((await after).data, {'user': 'alice'});
    });
  });

  group('a redirect', () {
    test('goes on with the token the request was sent with', () async {
      respond = (request, token) async {
        connection.token = 'bob';
        respond = sayWho;
        request.response.headers.set('location', '/you');
        await status(request, 302);
      };
      final res = await connection.request<Object>('/me');
      expect(res.data, {'user': 'alice'});
      expect(seen, ['alice /me', 'alice /you']);
    });
  });
}
