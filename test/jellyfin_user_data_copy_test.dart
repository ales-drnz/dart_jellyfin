// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// `JellyfinUserData.raw`, `copyWith` and `toJson`, and
/// `JellyfinItem.withUserData`: the pieces of an optimistic update.
library;

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:test/test.dart';

Map<String, Object?> _item() => {
  'Id': 'track1',
  'Name': 'Track 1',
  'Type': 'Audio',
  'AlbumId': 'album1',
  'RunTimeTicks': 1800000000,
  'UserData': {
    'PlaybackPositionTicks': 600000000,
    'PlayCount': 2,
    'IsFavorite': false,
    'Played': false,
    'LastPlayedDate': '2026-11-30T10:00:00.0000000Z',
    'Key': 'k1',
    'ItemId': 'track1',
    'UnplayedItemCount': 3,
  },
};

void main() {
  setUpAll(() => JellyfinClient.keepRaw = true);

  group('JellyfinUserData', () {
    test('raw is the record as it came', () {
      final data = JellyfinItem.fromJson(_item()).userData!;
      expect(data.raw!['ItemId'], 'track1');
      expect(data.raw!['UnplayedItemCount'], 3);
    });

    test('one built in code has no raw', () {
      const data = JellyfinUserData(
        playCount: 0,
        isFavorite: false,
        played: false,
      );
      expect(data.raw, isNull);
      expect(data.toJson(), {
        'PlayCount': 0,
        'IsFavorite': false,
        'Played': false,
      });
    });

    test('copyWith replaces what it is given and keeps the rest', () {
      final data = JellyfinItem.fromJson(_item()).userData!;
      final copy = data.copyWith(isFavorite: true, playCount: 3);
      expect(copy.isFavorite, isTrue);
      expect(copy.playCount, 3);
      expect(copy.playbackPositionTicks, 600000000);
      expect(copy.lastPlayedDate, DateTime.utc(2026, 11, 30, 10));
      expect(copy.key, 'k1');
      expect(copy.raw, same(data.raw));
    });

    test('toJson writes the fields over raw and reads back the same', () {
      final data = JellyfinItem.fromJson(
        _item(),
      ).userData!.copyWith(likes: true, rating: 7.5);
      final json = data.toJson();
      expect(json['ItemId'], 'track1');
      expect(json['Likes'], true);
      expect(json['Rating'], 7.5);
      final back = JellyfinUserData.fromJson(json);
      expect(back.likes, isTrue);
      expect(back.rating, 7.5);
      expect(back.lastPlayedDate, data.lastPlayedDate);
      expect(back.playbackPositionTicks, data.playbackPositionTicks);
    });
  });

  group('JellyfinItem.withUserData', () {
    test('replaces the user data and the UserData of raw', () {
      final item = JellyfinItem.fromJson(_item());
      final shown = item.withUserData(
        item.userData!.copyWith(isFavorite: true, played: true),
      );
      expect(shown.isFavorite, isTrue);
      expect(shown.userData!.played, isTrue);
      expect(shown.userData!.playCount, 2);
      expect((shown.raw!['UserData']! as Map)['IsFavorite'], true);
      expect(shown.id, 'track1');
      expect(shown.name, 'Track 1');
      expect(shown.albumId, 'album1');
      expect(shown.runTimeTicks, 1800000000);
      // The item it came from is untouched.
      expect(item.isFavorite, isFalse);
      expect((item.raw!['UserData']! as Map)['IsFavorite'], false);
    });

    test('null takes the user data away', () {
      final shown = JellyfinItem.fromJson(_item()).withUserData(null);
      expect(shown.userData, isNull);
      expect(shown.raw!.containsKey('UserData'), isFalse);
      expect(shown.id, 'track1');
    });

    test('an item without user data gets one', () {
      final item = JellyfinItem.fromJson({..._item()}..remove('UserData'));
      final shown = item.withUserData(
        const JellyfinUserData(
          playCount: 0,
          isFavorite: false,
          played: false,
        ).copyWith(isFavorite: true),
      );
      expect(shown.isFavorite, isTrue);
    });
  });
}
