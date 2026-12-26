// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// Ids on the wire: one path segment each, never an empty one.
library;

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
      'images.fetch': (c, id) => c.images.fetch(itemId: id),
      'images.listItemImages': (c, id) => c.images.listItemImages(itemId: id),
      'videos.additionalParts': (c, id) => c.videos.additionalParts(itemId: id),
      'studios.byName': (c, id) => c.studios.byName(name: id),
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

    final builders = <String, String Function(JellyfinClient, String)>{
      'images.url': (c, id) => c.images.url(itemId: id),
      'images.pathUrl': (c, id) =>
          c.images.pathUrl(itemId: id, tag: 't', maxWidth: 1, maxHeight: 1),
      'items.downloadUrl': (c, id) => c.items.downloadUrl(itemId: id),
      'items.fileUrl': (c, id) => c.items.fileUrl(itemId: id),
      'audio.universalStreamUrl': (c, id) =>
          c.audio.universalStreamUrl(itemId: id),
      'audio.directStreamUrl': (c, id) =>
          c.audio.directStreamUrl(itemId: id).$1,
      'videos.streamUrl': (c, id) => c.videos.streamUrl(itemId: id).$1,
      'subtitles.playlistUrl': (c, id) => c.subtitles.playlistUrl(
        itemId: 'i',
        mediaSourceId: id,
        index: 1,
        segmentLength: 10,
      ),
      'trickplay.tileUrl': (c, id) =>
          c.trickplay.tileUrl(itemId: id, width: 320, index: 0),
    };
    for (final MapEntry(key: name, value: build) in builders.entries) {
      test('$name throws at once for an empty id', () {
        for (final bad in ['', '.', '..']) {
          expect(() => build(jf, bad), throwsArgumentError, reason: '"$bad"');
        }
      });

      test('$name keeps the id in one segment', () {
        final uri = Uri.parse(build(jf, 'a/../b?c'));
        expect(uri.pathSegments, contains('a/../b?c'));
      });
    }

    test('an id the server gave goes as it is', () async {
      await jf.items.byId(itemId: '43bcfb95f26c4f8d84f87b2ac5b8ab72');
      expect(adapter.path, '/Items/43bcfb95f26c4f8d84f87b2ac5b8ab72');
    });
  });
}
