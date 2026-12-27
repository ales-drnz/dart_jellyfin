// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// Calls whose answer, or whose address, is not what the names suggest,
/// with the answers Jellyfin 12.4 gives.
library;

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:test/test.dart';

import '_helpers/capturing_client.dart';

const _credentials = JellyfinCredentials(
  client: 'c',
  device: 'd',
  deviceId: 'device-1',
  version: '1',
);

void main() {
  late CapturingAdapter adapter;
  late JellyfinClient client;

  setUp(() {
    adapter = CapturingAdapter();
    client = JellyfinClient(
      credentials: _credentials,
      baseUrl: 'http://srv.test',
      httpClient: adapter,
    )..setSession(token: 't', userId: 'u1');
  });

  tearDown(() => client.close());

  group('openLiveStream', () {
    test('answers the source that was opened', () async {
      adapter.respond = (_) => CannedResponse.json({
        'MediaSource': {'Id': 'm1', 'LiveStreamId': 'live-1'},
      });
      final info = await client.mediaInfo.openLiveStream(
        openToken: 'o',
        playSessionId: 'play-1',
      );
      expect(info.mediaSources.single.id, 'm1');
      expect(info.mediaSources.single.liveStreamId, 'live-1');
      expect(info.playSessionId, 'play-1');
    });

    test('an answer without a source has none', () async {
      adapter.respond = (_) => CannedResponse.json(<String, Object?>{});
      final info = await client.mediaInfo.openLiveStream(openToken: 'o');
      expect(info.mediaSources, isEmpty);
    });
  });

  group('userImageUrl', () {
    test('names the signed-in user', () {
      final url = Uri.parse(client.images.userImageUrl(tag: 'x'));
      expect(url.path, '/UserImage');
      expect(url.queryParameters, {'userId': 'u1', 'tag': 'x'});
    });

    test('names another user', () {
      final url = Uri.parse(client.images.userImageUrl(userId: 'u2'));
      expect(url.queryParameters, {'userId': 'u2'});
    });
  });

  // The server answers 404 to `/Persons/AC%2FDC`, and makes a genre named
  // `AC%2FDC` out of `/Genres/AC%2FDC`.
  group('a name with a slash', () {
    setUp(() {
      adapter.respond = (r) => switch (r.uri.path) {
        '/Persons' || '/Genres' || '/Studios' => CannedResponse.json({
          'Items': [
            {'Id': 'x1', 'Name': 'AC/DC Tribute'},
            {'Id': 'x2', 'Name': 'ac/dc'},
          ],
          'TotalRecordCount': 2,
        }),
        '/Items/x2' => CannedResponse.json({'Id': 'x2', 'Name': 'ac/dc'}),
        _ => CannedResponse.json({'title': 'Not Found'}, status: 404),
      };
    });

    final lookups = <String, Future<JellyfinItem?> Function(String name)>{
      'artists': (name) => client.artists.byName(name: name),
      'persons': (name) => client.persons.byName(name: name),
      'genres': (name) => client.genres.byName(name: name),
      'studios': (name) => client.studios.byName(name: name),
    };
    for (final MapEntry(key: name, value: byName) in lookups.entries) {
      test('is found by $name.byName', () async {
        expect((await byName('AC/DC'))?.id, 'x2');
        expect(
          adapter.requests.map((r) => r.uri.path),
          everyElement(isNot(contains('%2F'))),
        );
      });

      test('that no one has is null in $name.byName', () async {
        expect(await byName('AC/D'), isNull);
      });
    }

    test('of artists.byName is searched for among the artists', () async {
      await client.artists.byName(name: 'AC/DC');
      expect(adapter.requests.first.uri.queryParametersAll['personTypes'], [
        'Artist',
        'AlbumArtist',
      ]);
    });
  });

  // The search of `/Persons` takes the accents and the capitals off the term,
  // but off the names only the ASCII capitals. That of `/Genres` and
  // `/Studios` cleans both sides.
  group('a name with a slash and letters outside ASCII', () {
    const names = ['Café/Crème', 'Кино/Песня', 'Ä/Ö', 'Say "hi"/é', '日本/東京'];
    const plain = {'é': 'e', 'è': 'e', 'ä': 'a', 'ö': 'o'};
    String clean(String s) => s.toLowerCase().split('').map((c) {
      return plain[c] ?? c;
    }).join();
    String lowerAscii(String s) =>
        s.replaceAllMapped(RegExp('[A-Z]'), (m) => m[0]!.toLowerCase());

    setUp(() {
      adapter.respond = (r) {
        final path = r.uri.pathSegments;
        if (path case ['Items', final id]) {
          return CannedResponse.json({'Id': id, 'Name': names[int.parse(id)]});
        }
        final seen = path.single == 'Persons' ? lowerAscii : clean;
        final term = clean(r.uri.queryParameters['searchTerm']!);
        return CannedResponse.json({
          'Items': [
            for (final (i, name) in names.indexed)
              if (seen(name).contains(term)) {'Id': '$i', 'Name': name},
          ],
        });
      };
    });

    for (final (i, name) in names.indexed) {
      test('finds $name', () async {
        expect((await client.artists.byName(name: name))?.id, '$i');
        expect((await client.persons.byName(name: name))?.id, '$i');
        expect((await client.genres.byName(name: name))?.id, '$i');
        expect((await client.studios.byName(name: name))?.id, '$i');
      });
    }

    test('is not read as another user', () async {
      final answer = adapter.respond!;
      adapter.respond = (r) {
        client.setSession(token: 'tok-b', userId: 'user-2');
        return answer(r);
      };
      await expectLater(
        client.persons.byName(name: 'Café/Crème'),
        throwsA(
          isA<JellyfinException>().having(
            (e) => e.type,
            'type',
            JellyfinErrorType.state,
          ),
        ),
      );
      expect(adapter.requests, hasLength(1));
    });

    test('is null when nobody has it', () async {
      expect(await client.artists.byName(name: 'Ö/Ä'), isNull);
      expect(await client.persons.byName(name: 'Caffè/Crème'), isNull);
    });
  });

  test(
    'a person named with dots is searched for, not put in the path',
    () async {
      adapter.respond = (r) => CannedResponse.json(
        r.uri.path == '/Persons'
            ? {
                'Items': [
                  {'Id': 'd', 'Name': '..'},
                ],
              }
            : {'Id': 'd', 'Name': '..'},
      );
      expect((await client.persons.byName(name: '..'))?.id, 'd');
      expect(adapter.path, '/Items/d');
    },
  );
}
