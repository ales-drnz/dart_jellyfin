// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// What `userData.update` puts in its body.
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

  // As 12.4 answers for a track rated 8: it derives Likes from the rating,
  // and a body with Likes alone sets the rating to 10.
  final read = JellyfinUserData.fromJson({
    'Rating': 8,
    'PlaybackPositionTicks': 0,
    'PlayCount': 2,
    'IsFavorite': true,
    'Likes': true,
    'Played': true,
    'Key': 'k',
    'ItemId': 't',
  });

  test('a record written back keeps its rating', () async {
    await jf.userData.update(itemId: 't', userData: read);
    expect(adapter.last!.json, {
      'PlaybackPositionTicks': 0,
      'PlayCount': 2,
      'IsFavorite': true,
      'Likes': true,
      'Played': true,
      'Rating': 8,
    });
  });

  group('a record changed with copyWith', () {
    test('sends a dislike that its old rating does not undo', () async {
      final copy = read.copyWith(likes: false);
      expect(copy.rating, 1);
      await jf.userData.update(itemId: 't', userData: copy);
      final body = adapter.last!.json! as Map;
      expect(body['Likes'], false);
      expect(body['Rating'], 1);
    });

    test('sends a new rating with the like that goes with it', () async {
      final copy = read.copyWith(rating: 3);
      expect(copy.likes, isFalse);
      await jf.userData.update(itemId: 't', userData: copy);
      final body = adapter.last!.json! as Map;
      expect(body['Likes'], false);
      expect(body['Rating'], 3);
    });

    test('keeps a rating when the like does not change', () {
      expect(read.copyWith(likes: true).rating, 8);
      expect(read.copyWith(isFavorite: false).rating, 8);
      expect(read.copyWith(isFavorite: false).likes, isTrue);
    });
  });

  group('single fields', () {
    test('only those given are sent', () async {
      await jf.userData.update(
        itemId: 't',
        position: const Duration(seconds: 90),
      );
      expect(adapter.last!.json, {'PlaybackPositionTicks': 900000000});
      await jf.userData.update(itemId: 't', rating: 7.5);
      expect(adapter.last!.json, {'Rating': 7.5});
    });

    test('all of them', () async {
      await jf.userData.update(
        itemId: 't',
        position: Duration.zero,
        playCount: 0,
        isFavorite: false,
        played: false,
        likes: false,
        rating: 2,
        lastPlayedDate: DateTime.utc(2026, 12, 2),
      );
      expect(adapter.last!.json, {
        'PlaybackPositionTicks': 0,
        'PlayCount': 0,
        'IsFavorite': false,
        'Likes': false,
        'LastPlayedDate': '2026-12-02T00:00:00.000Z',
        'Played': false,
        'Rating': 2,
      });
    });

    test('are written over a record', () async {
      await jf.userData.update(itemId: 't', userData: read, played: false);
      final body = adapter.last!.json! as Map;
      expect(body['Played'], false);
      expect(body['PlayCount'], 2);
      expect(body['Rating'], 8);
    });

    test('likes takes the place of the rating of a record', () async {
      await jf.userData.update(itemId: 't', userData: read, likes: false);
      final body = adapter.last!.json! as Map;
      expect(body['Likes'], false);
      expect(body, isNot(contains('Rating')));
    });
  });

  test('raw goes as it is', () async {
    await jf.userData.update(itemId: 't', raw: {'PlayedPercentage': 5});
    expect(adapter.last!.json, {'PlayedPercentage': 5});
  });
}
