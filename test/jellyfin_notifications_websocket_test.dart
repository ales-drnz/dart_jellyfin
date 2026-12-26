// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// The `/socket` connection against a real WebSocket server on a loopback
/// port: the handshake and what ends it, refusals, close codes, the app's
/// own connector.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_jellyfin/src/jellyfin_connection.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/io.dart';

const _token = 'secret-token-123';

const _credentials = JellyfinCredentials(
  client: 'Finova',
  device: 'iPhone',
  deviceId: 'abc',
  version: '1.2.3',
);

/// A server on a loopback port that hands every request to [handler].
Future<HttpServer> _serve(
  FutureOr<void> Function(HttpRequest request) handler,
) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => server.close(force: true));
  server.listen(handler);
  return server;
}

/// Upgrades [request]; the socket is closed when the test ends.
Future<WebSocket> _upgrade(HttpRequest request) async {
  final socket = await WebSocketTransformer.upgrade(request);
  addTearDown(socket.close);
  return socket;
}

/// A port that passes everything on to [server], and a function that cuts
/// its connections without a word, as a network that goes away does.
Future<(int port, void Function() cut)> _relay(HttpServer server) async {
  final relay = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final sockets = <Socket>[];
  void cut() {
    for (final socket in sockets) {
      socket.destroy();
    }
  }

  addTearDown(() async {
    cut();
    await relay.close();
  });
  relay.listen((near) async {
    final far = await Socket.connect(InternetAddress.loopbackIPv4, server.port);
    sockets.addAll([near, far]);
    near.listen(far.add, onDone: far.destroy, onError: (Object _) {});
    far.listen(near.add, onDone: near.destroy, onError: (Object _) {});
  });
  return (relay.port, cut);
}

JellyfinNotificationsApi _api(int port) => JellyfinNotificationsApi(
  JellyfinConnection(
    credentials: _credentials,
    baseUrl: 'http://127.0.0.1:$port',
  )..token = _token,
);

JellyfinClient _client(
  HttpServer server, {
  JellyfinWebSocketConnector? webSocketConnector,
}) {
  final client = JellyfinClient(
    credentials: _credentials,
    baseUrl: 'http://127.0.0.1:${server.port}',
    webSocketConnector: webSocketConnector,
  )..setSession(token: _token, userId: 'u');
  addTearDown(client.close);
  return client;
}

Matcher _throwsJellyfin(JellyfinErrorType type) =>
    throwsA(isA<JellyfinException>().having((e) => e.type, 'type', type));

/// In an isolate of its own: a handshake to [port] that times out, and
/// nothing else. The isolate exits once nothing holds it.
Future<void> _handshakeTimesOut(int port) async {
  try {
    await _api(port).connect(connectTimeout: const Duration(milliseconds: 100));
  } on JellyfinException {
    // The timeout, as expected.
  }
}

void main() {
  group('while connecting', () {
    for (final (name, close) in <(String, void Function(JellyfinClient))>[
      ('notifications.close()', (c) => c.notifications.close()),
      ('JellyfinClient.close()', (c) => c.close()),
    ]) {
      test('$name ends connect() and the socket is not leaked', () async {
        final gate = Completer<void>();
        final asked = Completer<void>();
        final closedByClient = Completer<void>();
        final frames = <Object?>[];
        final server = await _serve((request) async {
          asked.complete();
          await gate.future;
          (await _upgrade(
            request,
          )).listen(frames.add, onDone: closedByClient.complete);
        });
        final client = _client(server);

        final failed = expectLater(
          client.notifications.connect(
            keepAliveInterval: const Duration(milliseconds: 10),
          ),
          _throwsJellyfin(JellyfinErrorType.cancelled),
        );
        await asked.future;
        close(client);
        await failed;
        expect(client.notifications.isConnected, isFalse);

        // The handshake completes after the fact: the socket must be
        // closed, not left open and kept alive with nobody holding it.
        gate.complete();
        await closedByClient.future.timeout(const Duration(seconds: 5));
        expect(frames, isEmpty);
      });
    }

    test('close() drops the TCP connection, not only the wait', () async {
      final accepted = Completer<void>();
      final dropped = Completer<void>();
      // Takes the connection and never answers the handshake.
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((socket) {
        accepted.complete();
        addTearDown(socket.destroy);
        socket.listen((_) {}, onDone: dropped.complete, onError: (Object _) {});
      });
      final api = _api(server.port);
      final failed = expectLater(
        api.connect(connectTimeout: const Duration(seconds: 20)),
        _throwsJellyfin(JellyfinErrorType.cancelled),
      );
      await accepted.future;
      await api.close();
      await failed;
      await dropped.future.timeout(const Duration(seconds: 2));
    });

    test('a new connect() after a close does not wait for the old '
        'one', () async {
      final gate = Completer<void>();
      final asked = Completer<void>();
      var handshakes = 0;
      final server = await _serve((request) async {
        if (++handshakes == 1) {
          asked.complete();
          await gate.future;
        }
        await _upgrade(request);
      });
      final api = _client(server).notifications;
      final failed = expectLater(
        api.connect(),
        _throwsJellyfin(JellyfinErrorType.cancelled),
      );
      await asked.future;
      await api.close();
      await api.connect();
      await failed;
      gate.complete();
      expect(api.isConnected, isTrue);
    });

    test('a handshake that never answers times out, and says after how '
        'long', () async {
      final server = await _serve((request) {});
      await expectLater(
        _api(
          server.port,
        ).connect(connectTimeout: const Duration(milliseconds: 150)),
        throwsA(
          isA<JellyfinException>()
              .having((e) => e.type, 'type', JellyfinErrorType.timeout)
              .having((e) => e.message, 'message', contains('after 150 ms')),
        ),
      );
    });

    test('and leaves nothing behind: the isolate exits at once', () async {
      final server = await _serve((request) {}); // never answers
      final exited = ReceivePort();
      final watch = Stopwatch()..start();
      await Isolate.spawn(
        _handshakeTimesOut,
        server.port,
        onExit: exited.sendPort,
      );
      await exited.first.timeout(const Duration(seconds: 10));
      expect(watch.elapsed, lessThan(const Duration(milliseconds: 1500)));
    });
  });

  group('refused', () {
    for (final (status, type) in [
      (401, JellyfinErrorType.auth),
      (403, JellyfinErrorType.auth),
      (502, JellyfinErrorType.connection),
    ]) {
      test('with $status is $type, the token kept out of the '
          'message', () async {
        final server = await _serve((request) async {
          request.response.statusCode = status;
          await request.response.close();
        });
        await expectLater(
          _api(server.port).connect(),
          throwsA(
            isA<JellyfinException>()
                .having((e) => e.type, 'type', type)
                .having((e) => e.statusCode, 'statusCode', status)
                .having((e) => e.message, 'message', isNot(contains(_token))),
          ),
        );
      });
    }
  });

  group('ending', () {
    test('by the server leaves its code and reason; the next connection '
        'resets them', () async {
      var first = true;
      final server = await _serve((request) async {
        final closing = first;
        first = false;
        final socket = await _upgrade(request);
        if (closing) await socket.close(1008, 'signed out');
      });
      final api = _api(server.port);
      expect(api.closeCode, isNull);
      await (await api.connect()).drain<void>();
      expect(api.isConnected, isFalse);
      expect(api.closeCode, 1008);
      expect(api.closeReason, 'signed out');

      await api.connect();
      expect(api.closeCode, isNull);
      expect(api.closeReason, isNull);
      await api.close();
    });

    test('by a connection that drops leaves 1006', () async {
      final server = await _serve((request) async {
        (await _upgrade(request)).add('{"MessageType":"KeepAlive"}');
      });
      final (port, cut) = await _relay(server);
      final api = _api(port);
      await for (final _ in await api.connect()) {
        cut();
      }
      expect(api.isConnected, isFalse);
      expect(api.closeCode, 1006);
      expect(api.closeReason, anyOf(isNull, isEmpty));
    });

    test('by close() leaves no code', () async {
      final server = await _serve((request) async {
        (await _upgrade(request)).listen((_) {});
      });
      final api = _api(server.port);
      final stream = await api.connect();
      final done = stream.drain<void>();
      await api.close();
      await done;
      expect(api.closeCode, isNull);
    });

    test('JellyfinClient.close() closes an open socket', () async {
      final closedByClient = Completer<void>();
      final server = await _serve((request) async {
        (await _upgrade(
          request,
        )).listen((_) {}, onDone: closedByClient.complete);
      });
      final client = _client(server);
      final stream = await client.notifications.connect();
      final done = stream.drain<void>();

      client.close();

      expect(client.notifications.isConnected, isFalse);
      await done.timeout(const Duration(seconds: 5));
      await closedByClient.future.timeout(const Duration(seconds: 5));
    });
  });

  group('webSocketConnector', () {
    test('opens the socket the way the app wants', () async {
      final server = await _serve((request) async {
        // Stands for a proxy that asks for a header of its own.
        if (request.headers.value('x-proxy-key') != 'open') {
          request.response.statusCode = 403;
          await request.response.close();
          return;
        }
        (await _upgrade(request)).add('{"MessageType":"KeepAlive"}');
      });
      Uri? asked;
      Duration? limit;
      final client = _client(
        server,
        webSocketConnector: (uri, connectTimeout) {
          asked = uri;
          limit = connectTimeout;
          return IOWebSocketChannel.connect(
            uri,
            headers: {'x-proxy-key': 'open'},
            connectTimeout: connectTimeout,
          );
        },
      );
      final stream = await client
          .withCancelToken(JellyfinCancelToken())
          .notifications
          .connect(connectTimeout: const Duration(seconds: 7));
      expect((await stream.first).messageType, 'KeepAlive');
      expect(asked!.path, '/socket');
      expect(asked!.queryParameters['ApiKey'], _token);
      expect(limit, const Duration(seconds: 7));
    });

    test('connectTimeout holds even when the connector ignores it', () async {
      final server = await _serve((request) {}); // never answers
      final client = _client(
        server,
        webSocketConnector: (uri, _) => IOWebSocketChannel.connect(uri),
      );
      await expectLater(
        client.notifications.connect(
          connectTimeout: const Duration(milliseconds: 100),
        ),
        _throwsJellyfin(JellyfinErrorType.timeout),
      );
    });

    test('what it throws is a connection error', () async {
      final server = await _serve((request) {});
      final client = _client(
        server,
        webSocketConnector: (_, _) => throw StateError('no certificate'),
      );
      await expectLater(
        client.notifications.connect(),
        _throwsJellyfin(JellyfinErrorType.connection),
      );
      expect(client.notifications.isConnected, isFalse);
    });
  });
}
