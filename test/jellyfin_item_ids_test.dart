// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// Ids on the wire: one path segment each, never an empty one, and long
/// lists of them split over several requests.
library;

import 'dart:convert';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

import '_helpers/capturing_client.dart';
import '_helpers/timers.dart';

List<String> _ids(int n) => [for (var i = 0; i < n; i++) 'id$i'];

void main() {
  late CapturingAdapter adapter;
  late JellyfinClient jf;

  setUp(() {
    adapter = CapturingAdapter();
    jf = capturingClient(adapter);
  });

  group('an id in a path', () {
    final calls = <String, Future<Object?> Function(JellyfinClient, String)>{
      'items.byId': (c, id) => c.items.byId(itemId: id),
      'items.metadataEditorInfo': (c, id) =>
          c.items.metadataEditorInfo(itemId: id),
      'library.deleteItem': (c, id) => c.library.deleteItem(itemId: id),
      'library.similar': (c, id) => c.library.similarItems(itemId: id),
      'playlists.delete': (c, id) => c.playlists.delete(playlistId: id),
      'playlists.byId': (c, id) => c.playlists.byId(playlistId: id),
      'playlists.users': (c, id) => c.playlists.users(playlistId: id),
      'playlists.userAccess': (c, id) =>
          c.playlists.userAccess(playlistId: 'p', userId: id),
      'userData.get': (c, id) => c.userData.get(itemId: id),
      'images.listItemImages': (c, id) => c.images.listItemImages(itemId: id),
      'videos.additionalParts': (c, id) => c.videos.additionalParts(itemId: id),
      'liveTv.program': (c, id) => c.liveTv.program(programId: id),
      'plugins.manifest': (c, id) => c.plugins.manifest(pluginId: id),
    };
    for (final MapEntry(key: name, value: call) in calls.entries) {
      test('$name refuses an empty id through its Future', () async {
        for (final bad in ['', '.', '..']) {
          late Future<Object?> pending;
          expect(() => pending = call(jf, bad), returnsNormally);
          await expectLater(pending, throwsArgumentError, reason: '"$bad"');
        }
        expect(adapter.requests, isEmpty);
      });

      test('$name sends it as one segment', () async {
        try {
          await call(jf, 'x/../../Users?a');
        } on JellyfinException {
          // The canned answer does not fit every call.
        }
        expect(adapter.last!.uri.pathSegments, contains('x/../../Users?a'));
        expect(adapter.last!.uri.queryParameters, isNot(contains('a')));
      });
    }

    // Data an app reads for an item that may not have it: an album without
    // an artist, a track without a cover.
    final absent = <String, Future<Object?> Function(JellyfinClient)>{
      'images.fetch': (c) => c.images.fetch(itemId: ''),
      'audio.lyrics': (c) => c.audio.lyrics(itemId: ''),
      'subtitles.fetch': (c) =>
          c.subtitles.fetch(itemId: '', mediaSourceId: '', index: 0),
      'genres.byName': (c) => c.genres.byName(name: ''),
      'persons.byName': (c) => c.persons.byName(name: ''),
      'studios.byName': (c) => c.studios.byName(name: ''),
    };
    for (final MapEntry(key: name, value: call) in absent.entries) {
      test('$name answers null for an empty one, without a request', () async {
        expect(await call(jf), isNull);
        expect(adapter.requests, isEmpty);
      });
    }

    // An app builds the address of a cover while it draws a list, and an
    // item may have none: a builder never throws for the id.
    final builders =
        <String, (String, String Function(JellyfinClient, String))>{
          'images.url': (
            '/Items/{id}/Images/Primary',
            (c, id) => c.images.url(itemId: id),
          ),
          'images.pathUrl': (
            '/Items/{id}/Images/Primary/0/t/',
            (c, id) => c.images.pathUrl(
              itemId: id,
              tag: 't',
              maxWidth: 1,
              maxHeight: 1,
            ),
          ),
          'images.artistImageUrl': (
            '/Artists/{id}/Images/Primary',
            (c, id) => c.images.artistImageUrl(artistName: id),
          ),
          'items.downloadUrl': (
            '/Items/{id}/Download?',
            (c, id) => c.items.downloadUrl(itemId: id),
          ),
          'items.fileUrl': (
            '/Items/{id}/File?',
            (c, id) => c.items.fileUrl(itemId: id),
          ),
          'audio.universalStreamUrl': (
            '/Audio/{id}/universal?',
            (c, id) => c.audio.universalStreamUrl(itemId: id),
          ),
          'audio.directStreamUrl': (
            '/Audio/{id}/stream',
            (c, id) => c.audio.directStreamUrl(itemId: id).$1,
          ),
          'audio.transcodedStreamUrl': (
            '/Audio/{id}/stream.mp3?',
            (c, id) => c.audio
                .transcodedStreamUrl(
                  itemId: id,
                  container: 'mp3',
                  audioCodec: 'mp3',
                  playSessionId: 's',
                )
                .$1,
          ),
          'videos.streamUrl': (
            '/Videos/{id}/stream',
            (c, id) => c.videos.streamUrl(itemId: id).$1,
          ),
          'videos.attachmentUrl': (
            '/Videos/{id}/{id}/Attachments/1',
            (c, id) => c.videos.attachmentUrl(
              videoId: id,
              mediaSourceId: id,
              index: 1,
            ),
          ),
          'hls.videoMasterUrl': (
            '/Videos/{id}/master.m3u8?',
            (c, id) => c.hls.videoMasterUrl(itemId: id, mediaSourceId: id),
          ),
          'subtitles.streamUrl': (
            '/Videos/{id}/{id}/Subtitles/1/Stream.vtt',
            (c, id) =>
                c.subtitles.streamUrl(itemId: id, mediaSourceId: id, index: 1),
          ),
          'subtitles.playlistUrl': (
            '/Videos/{id}/{id}/Subtitles/1/subtitles.m3u8?',
            (c, id) => c.subtitles.playlistUrl(
              itemId: id,
              mediaSourceId: id,
              index: 1,
              segmentLength: 10,
            ),
          ),
          'subtitles.fallbackFontUrl': (
            '/FallbackFont/Fonts/{id}?',
            (c, id) => c.subtitles.fallbackFontUrl(name: id),
          ),
          'trickplay.tileUrl': (
            '/Videos/{id}/Trickplay/320/0.jpg?',
            (c, id) => c.trickplay.tileUrl(itemId: id, width: 320, index: 0),
          ),
          'plugins.imageUrl': (
            '/Plugins/{id}/{id}/Image',
            (c, id) => c.plugins.imageUrl(pluginId: id, version: id),
          ),
          'liveTv.liveStreamFileUrl': (
            '/LiveTv/LiveStreamFiles/{id}/stream.{id}?',
            (c, id) => c.liveTv.liveStreamFileUrl(streamId: id, container: id),
          ),
        };
    for (final MapEntry(key: name, value: (path, build)) in builders.entries) {
      test('$name takes any id, an empty one too', () {
        for (final id in ['', '.', '..', '43bcfb95f26c4f8d84f87b2ac5b8ab72']) {
          expect(
            build(jf, id),
            startsWith('https://jf.example.test${path.replaceAll('{id}', id)}'),
          );
        }
      });
    }

    test('an id the server gave goes as it is', () async {
      await jf.items.byId(itemId: '43bcfb95f26c4f8d84f87b2ac5b8ab72');
      expect(adapter.path, '/Items/43bcfb95f26c4f8d84f87b2ac5b8ab72');
    });
  });

  group('a long list of ids', () {
    final calls =
        <String, (String, Future<void> Function(JellyfinClient, List<String>))>{
          'playlists.addItems': (
            'ids',
            (c, ids) => c.playlists.addItems(playlistId: 'p', itemIds: ids),
          ),
          'playlists.removeItems': (
            'entryIds',
            (c, ids) => c.playlists.removeItems(
              playlistId: 'p',
              entryIds: [for (final id in ids) JellyfinPlaylistEntryId(id)],
            ),
          ),
          'collection.addItems': (
            'ids',
            (c, ids) => c.collection.addItems(collectionId: 'c', ids: ids),
          ),
          'collection.removeItems': (
            'ids',
            (c, ids) => c.collection.removeItems(collectionId: 'c', ids: ids),
          ),
          'library.deleteItems': (
            'ids',
            (c, ids) => c.library.deleteItems(ids: ids),
          ),
        };
    for (final MapEntry(key: name, value: (key, call)) in calls.entries) {
      test('$name goes in groups of 100, in order', () async {
        await call(jf, _ids(250));
        final sent = [
          for (final r in adapter.requests) r.uri.queryParametersAll[key]!,
        ];
        expect(sent.map((g) => g.length), [100, 100, 50]);
        expect(sent.expand((g) => g), _ids(250));
        final method = adapter.requests.first.method;
        expect(adapter.requests.map((r) => r.method).toSet(), {method});
      });

      test('$name stops at the first failure with its error', () async {
        adapter.respond = (r) => adapter.requests.length == 2
            ? CannedResponse.json({'title': 'No'}, status: 403)
            : null;
        await expectLater(
          call(jf, _ids(250)),
          throwsA(
            isA<JellyfinException>().having((e) => e.statusCode, 'status', 403),
          ),
        );
        expect(adapter.requests, hasLength(2));
      });

      final changes = <(String, void Function())>[
        ('user', () => jf.setSession(token: 'tok-b', userId: 'user-2')),
        ('server', () => jf.connect('https://other.example.test')),
      ];
      for (final (what, change) in changes) {
        test('$name stops when the $what changes between groups', () async {
          adapter.respond = (_) {
            if (adapter.requests.length == 1) change();
            return null;
          };
          await expectLater(
            call(jf, _ids(150)),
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
      }

      test('$name sends nothing for an empty list', () async {
        await call(jf, const []);
        expect(adapter.requests, isEmpty);
      });
    }

    test('every group of playlists.addItems names the user', () async {
      await jf.playlists.addItems(playlistId: 'p', itemIds: _ids(101));
      expect(
        [for (final r in adapter.requests) r.uri.queryParameters['userId']],
        ['user-1', 'user-1'],
      );
    });

    test('a rename waits after groups that went in before a failure', () async {
      adapter.respond = (r) => adapter.requests.length == 2
          ? CannedResponse.json({'title': 'No'}, status: 403)
          : null;
      await expectLater(
        jf.playlists.addItems(playlistId: 'p', itemIds: _ids(150)),
        throwsA(isA<JellyfinException>()),
      );
      const settle = JellyfinPlaylistsApi.renameSettle;
      final asked = <Duration>[];
      await notingTimers(
        () => jf.playlists.rename(playlistId: 'p', name: 'n'),
        asked: asked,
        skip: (wait) => wait <= settle,
      );
      expect(
        asked,
        contains(allOf(greaterThan(settle * 0.5), lessThanOrEqualTo(settle))),
      );
    });
  });

  group('a lookup by name', () {
    const zeros = '00000000000000000000000000000000';
    for (final id in [zeros, '00000000-0000-0000-0000-000000000000']) {
      test('answered with id $id is null', () async {
        adapter.respond = (_) => CannedResponse.json({'Id': id, 'Name': null});
        expect(await jf.genres.byName(name: 'no-such'), isNull);
        expect(await jf.studios.byName(name: 'no-such'), isNull);
        expect(await jf.persons.byName(name: 'no-such'), isNull);
        expect(await jf.years.byYear(year: 1801), isNull);
      });
    }

    test('answered with a real id is the item', () async {
      adapter.respond = (_) =>
          CannedResponse.json({'Id': 'a0', 'Name': 'Rock'});
      expect((await jf.genres.byName(name: 'Rock'))!.name, 'Rock');
      expect((await jf.years.byYear(year: 2001))!.id, 'a0');
    });
  });

  group('items.byIds', () {
    // Answers the known ids it is asked for, in an order of its own.
    void serve(bool Function(String id) known) => adapter.respond = (r) {
      final asked = r.uri.queryParametersAll['ids']!;
      return CannedResponse.json({
        'Items': [
          for (final id in asked.reversed)
            if (known(id)) {'Id': id, 'Name': id},
        ],
      });
    };

    test('an empty list asks nothing', () async {
      expect(await jf.items.byIds(itemIds: []), isEmpty);
      expect(adapter.requests, isEmpty);
    });

    test('answers in the order asked, without the missing ones', () async {
      serve((id) => id != 'id7');
      final items = await jf.items.byIds(itemIds: _ids(250));
      expect(items.map((i) => i.id), _ids(250)..remove('id7'));
      expect(adapter.requests, hasLength(3));
      expect(adapter.query['limit'], ['50']);
    });

    test('every group goes as the user and to the server of the call, '
        'whatever changes after it', () async {
      serve((_) => true);
      final pending = jf.items.byIds(itemIds: _ids(250));
      jf
        ..connect('https://other.example.test')
        ..setSession(token: 'tok-b', userId: 'user-2');
      expect(await pending, hasLength(250));
      expect(adapter.requests, hasLength(3));
      for (final r in adapter.requests) {
        expect(r.uri.host, 'jf.example.test');
        expect(r.uri.queryParameters['userId'], 'user-1');
        expect(r.headers.values.join(), isNot(contains('tok-b')));
      }
    });

    test('twenty groups at a time, however many there are', () async {
      final client = _SlowClient();
      final slow = JellyfinClient(
        baseUrl: 'https://jf.example.test',
        credentials: jf.credentials,
        httpClient: client,
      )..setSession(token: 'tok', userId: 'user-1');
      final items = await slow.items.byIds(itemIds: _ids(2550));
      expect(items.map((i) => i.id), _ids(2550));
      expect(client.asked, 26);
      expect(client.most, 20);
    });

    test(
      'a change of user stops it before the groups still to be sent',
      () async {
        serve((_) => true);
        final pending = jf.items.byIds(itemIds: _ids(2050));
        jf.setSession(token: 'tok-b', userId: 'user-2');
        await expectLater(
          pending,
          throwsA(
            isA<JellyfinException>().having(
              (e) => e.type,
              'type',
              JellyfinErrorType.state,
            ),
          ),
        );
        expect(adapter.requests, hasLength(20));
      },
    );

    test('a failure is thrown, and no group is sent after it', () async {
      serve((_) => true);
      final answer = adapter.respond!;
      adapter.respond = (request) => adapter.requests.length == 1
          ? CannedResponse(403, const [])
          : answer(request);
      await expectLater(
        jf.items.byIds(itemIds: _ids(4000)),
        throwsA(
          isA<JellyfinException>().having((e) => e.statusCode, 'status', 403),
        ),
      );
      expect(adapter.requests, hasLength(20));
    });

    test('an id given twice comes back twice and is asked once', () async {
      serve((_) => true);
      final items = await jf.items.byIds(itemIds: ['b', 'a', 'b']);
      expect(items.map((i) => i.id), ['b', 'a', 'b']);
      expect(adapter.query['ids'], ['b', 'a']);
    });

    test('a GUID with dashes and capitals finds its item', () async {
      adapter.respond = (_) => CannedResponse.json({
        'Items': [
          {'Id': '43bcfb95f26c4f8d84f87b2ac5b8ab72', 'Name': 'n'},
        ],
      });
      final items = await jf.items.byIds(
        itemIds: ['43BCFB95-F26C-4F8D-84F8-7B2AC5B8AB72'],
        fields: JellyfinItemsApi.browseFields,
      );
      expect(items.single.name, 'n');
      expect(adapter.query['fields'], isNotEmpty);
    });

    test('unreadable and empty ids do not bring the whole library', () async {
      adapter.respond = (_) => CannedResponse.json({
        'Items': [
          {'Id': 'other', 'Name': 'n'},
        ],
      });
      expect(await jf.items.byIds(itemIds: ['x', '']), isEmpty);
      expect(adapter.query['limit'], ['2']);
    });
  });
}

/// Answers each request a little later, and counts how many wait together.
final class _SlowClient extends http.BaseClient {
  int asked = 0;
  int most = 0;
  int _waiting = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    asked++;
    if (++_waiting > most) most = _waiting;
    await pumpEventQueue();
    _waiting--;
    final ids = request.url.queryParametersAll['ids']!;
    return http.StreamedResponse(
      Stream.value(
        utf8.encode(
          jsonEncode({
            'Items': [
              for (final id in ids) {'Id': id},
            ],
          }),
        ),
      ),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
}
