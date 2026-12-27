@TestOn('vm')
library;

import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_jellyfin/io.dart';
import 'package:test/test.dart';

void main() {
  late HttpServer server;
  late Directory dir;
  late JellyfinClient client;
  late void Function(HttpResponse res) answer;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('odd_downloads');
    server = await HttpServer.bind('127.0.0.1', 0);
    server.listen((req) async {
      answer(req.response);
      await req.response.close();
    });
    client = JellyfinClient(
      credentials: const JellyfinCredentials(
        client: 'a',
        device: 'b',
        deviceId: 'c',
        version: '1',
      ),
      baseUrl: 'http://127.0.0.1:${server.port}',
      maxConnectionsPerHost: 1,
    )..setSession(token: 't', userId: 'u');
  });
  tearDown(() async {
    client.close();
    await server.close(force: true);
    await dir.delete(recursive: true);
  });

  test('a body in an encoding nobody asked for is not saved as the file', () {
    answer = (res) {
      res.headers.set('content-encoding', 'br');
      res.add([0x0b, 3, 0x80, 1]);
    };
    expect(
      client.downloadToFile(
        'http://127.0.0.1:${server.port}/f',
        '${dir.path}/f',
      ),
      throwsA(isA<JellyfinException>()),
    );
  });

  test('a range nobody asked for is not saved as the whole file', () {
    answer = (res) {
      res.statusCode = 206;
      res.headers.set('content-range', 'bytes 0-3/100');
      res.add([1, 2, 3, 4]);
    };
    expect(
      client.downloadToFile(
        'http://127.0.0.1:${server.port}/f',
        '${dir.path}/f',
      ),
      throwsA(isA<JellyfinException>()),
    );
  });
}
