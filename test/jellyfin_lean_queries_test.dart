// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// The switches that make a list lighter for the server and on the wire:
/// no total count, fewer image types, no user data. Each is sent only
/// when it differs from the server's default.
library;

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:test/test.dart';

import '_helpers/capturing_client.dart';

void main() {
  late CapturingAdapter adapter;
  late JellyfinClient client;

  setUp(() {
    adapter = CapturingAdapter();
    client = capturingClient(adapter);
  });

  group('enableTotalRecordCount: false', () {
    final calls = <String, Future<Object?> Function(JellyfinClient)>{
      '/Artists': (c) => c.artists.musicArtists(enableTotalRecordCount: false),
      '/Artists/AlbumArtists': (c) =>
          c.artists.musicAlbumArtists(enableTotalRecordCount: false),
      '/Genres': (c) => c.genres.list(enableTotalRecordCount: false),
      '/Studios': (c) => c.studios.list(enableTotalRecordCount: false),
      '/UserItems/Resume': (c) => c.items.resume(enableTotalRecordCount: false),
    };
    for (final MapEntry(key: path, value: call) in calls.entries) {
      test('is sent by $path', () async {
        await call(client);
        expect(adapter.path, path);
        expect(adapter.query['enableTotalRecordCount'], ['false']);
      });
    }

    test('is left out by default: the server counts', () async {
      await client.artists.musicArtists();
      await client.genres.list();
      await client.items.resume();
      expect(adapter.query.containsKey('enableTotalRecordCount'), isFalse);
    });
  });

  test('resume trims a home row', () async {
    await client.items.resume(
      fields: const [JellyfinItemField.primaryImageAspectRatio],
      imageTypeLimit: 1,
      enableImageTypes: const ['Primary', 'Thumb'],
      enableUserData: false,
    );
    expect(adapter.query['fields'], ['PrimaryImageAspectRatio']);
    expect(adapter.query['imageTypeLimit'], ['1']);
    expect(adapter.query['enableImageTypes'], ['Primary', 'Thumb']);
    expect(adapter.query['enableUserData'], ['false']);
  });

  test('latest trims a home row, and sends nothing extra by default', () async {
    adapter.respond = (_) => CannedResponse.json(const <Object?>[]);
    await client.items.latest();
    expect(adapter.query.keys, isNot(contains('imageTypeLimit')));
    expect(adapter.query.keys, isNot(contains('enableUserData')));
    await client.items.latest(
      imageTypeLimit: 1,
      enableImageTypes: const ['Primary'],
      enableUserData: false,
    );
    expect(adapter.path, '/Items/Latest');
    expect(adapter.query['imageTypeLimit'], ['1']);
    expect(adapter.query['enableImageTypes'], ['Primary']);
    expect(adapter.query['enableUserData'], ['false']);
  });

  test('list and the artist lists take enableImageTypes', () async {
    await client.items.list(enableImageTypes: const ['Primary']);
    expect(adapter.query['enableImageTypes'], ['Primary']);
    await client.artists.musicArtists(
      imageTypeLimit: 1,
      enableImageTypes: const ['Primary'],
    );
    expect(adapter.query['imageTypeLimit'], ['1']);
    expect(adapter.query['enableImageTypes'], ['Primary']);
  });
}
