// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

@TestOn('vm')
library;

import 'dart:convert';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const _credentials = JellyfinCredentials(
  client: 'TestApp',
  device: 'TestDevice',
  deviceId: 'test-device',
  version: '1.0.0',
);

JellyfinClient _client({int jsonIsolateThreshold = 50 * 1024}) {
  final jf = JellyfinClient(
    credentials: _credentials,
    httpClient: MockClient(
      (_) async => http.Response(
        jsonEncode({'Id': 's', 'Version': '12.4.0'}),
        200,
        headers: {'content-type': 'application/json'},
      ),
    ),
    jsonIsolateThreshold: jsonIsolateThreshold,
  )..connect('http://server.test');
  addTearDown(jf.close);
  return jf;
}

void main() {
  tearDown(() => JellyfinClient.keepRaw = false);

  test('models keep no raw by default', () async {
    expect(JellyfinClient.keepRaw, isFalse);
    final info = await _client().system.publicInfo();
    expect(info.id, 's');
    expect(info.raw, isNull);
  });

  test('keepRaw keeps the decoded body', () async {
    JellyfinClient.keepRaw = true;
    final info = await _client().system.publicInfo();
    expect(info.raw, isNotNull);
    expect(info.id, 's');
  });

  test('keepRaw reaches the isolate a large answer is parsed on', () async {
    final background = _client(jsonIsolateThreshold: 0);
    expect((await background.system.publicInfo()).raw, isNull);
    JellyfinClient.keepRaw = true;
    expect((await background.system.publicInfo()).raw, isNotNull);
  });

  test('a live source names its open token and live stream id', () {
    final source = JellyfinMediaSource.fromJson({
      'Id': 'm',
      'RequiresOpening': true,
      'OpenToken': 'open-1',
      'LiveStreamId': 'live-1',
    });
    expect(source.requiresOpening, isTrue);
    expect(source.openToken, 'open-1');
    expect(source.liveStreamId, 'live-1');
    expect(JellyfinMediaSource.fromJson({'Id': 'm'}).requiresOpening, isFalse);
  });

  test('keepRaw counts as it was when the request started', () async {
    final c = _client();
    JellyfinClient.keepRaw = true;
    final kept = c.system.publicInfo();
    JellyfinClient.keepRaw = false;
    final dropped = c.system.publicInfo();
    expect((await kept).raw, isNotNull);
    expect((await dropped).raw, isNull);
    expect(JellyfinClient.keepRaw, isFalse);
  });

  test('a user and a series timer keep raw with the switch off', () {
    expect(JellyfinUser.fromJson({'Id': 'u', 'Name': 'n'}).raw, isNotEmpty);
    expect(JellyfinSeriesTimer.fromJson({'Id': 't'}).raw, isNotEmpty);
  });
}
