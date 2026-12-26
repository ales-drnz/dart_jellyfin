// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// `system.ping()`: what counts as a Jellyfin server.
library;

import 'dart:convert';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:test/test.dart';

import '_helpers/capturing_client.dart';

void main() {
  late CapturingAdapter adapter;
  late JellyfinClient jf;

  setUp(() {
    adapter = CapturingAdapter();
    jf = capturingClient(adapter);
  });

  test('is true for an answer with a server id', () async {
    adapter.body = jsonEncode({'Id': 'abc', 'ServerName': 'Home'});
    expect(await jf.system.ping(), isTrue);
    expect(adapter.path, '/System/Info/Public');
  });

  for (final body in [
    '{"hello":"router"}',
    '{"Id":""}',
    '{"Id":null}',
    '[]',
    '',
    '<html></html>',
  ]) {
    test('is false for another service that answers "$body"', () async {
      adapter.body = body;
      expect(await jf.system.ping(), isFalse);
    });
  }

  test('never throws: cancelled, or closed, is false', () async {
    final token = JellyfinCancelToken()..cancel();
    expect(await jf.withCancelToken(token).system.ping(), isFalse);
    jf.close();
    expect(await jf.system.ping(), isFalse);
  });
}
