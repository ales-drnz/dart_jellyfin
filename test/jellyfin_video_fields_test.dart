// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// The fields a video app reads (ratings, external ids, stream choice),
/// the times as a [Duration], a session's play state and what the models
/// print.
library;

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:test/test.dart';

Map<String, Object?> _movie() => {
  'Id': 'm1',
  'Name': 'Film',
  'Type': 'Movie',
  'RunTimeTicks': 72000000000,
  'ProviderIds': {'Imdb': 'tt1', 'Tmdb': '2'},
  'OfficialRating': 'PG-13',
  'CommunityRating': 7,
  'Studios': [
    {'Name': 'Studio', 'Id': 's1'},
  ],
  'Taglines': ['One line.'],
  'UserData': {
    'PlaybackPositionTicks': 600000000,
    'PlayCount': 1,
    'IsFavorite': false,
    'Played': false,
    'UnplayedItemCount': 3,
  },
  'MediaSources': [
    {
      'Id': 'm1',
      'Name': 'Director cut',
      'DefaultAudioStreamIndex': 1,
      'DefaultSubtitleStreamIndex': 2,
      'MediaStreams': [
        {
          'Type': 'Video',
          'Index': 0,
          'Width': 3840,
          'Height': 2160,
          'VideoRange': 'HDR',
        },
        {
          'Type': 'Audio',
          'Index': 1,
          'DisplayTitle': 'English - AC3 - 5.1',
          'ChannelLayout': '5.1',
          'VideoRange': 'Unknown',
        },
        {
          'Type': 'Subtitle',
          'Index': 2,
          'IsForced': true,
          'IsExternal': true,
          'IsHearingImpaired': true,
        },
      ],
    },
  ],
};

void main() {
  void expectMovie(JellyfinItem item) {
    expect(item.providerIds, {'Imdb': 'tt1', 'Tmdb': '2'});
    expect(item.officialRating, 'PG-13');
    expect(item.communityRating, 7.0);
    expect(item.studios.single.name, 'Studio');
    expect(item.studios.single.id, 's1');
    expect(item.taglines, ['One line.']);
    expect(item.duration, const Duration(hours: 2));
  }

  test('an item', () {
    expectMovie(JellyfinItem.fromJson(_movie()));
  });

  test('an item without them', () {
    final item = JellyfinItem.fromJson({
      'Id': 'x',
      'Name': 'X',
      'ProviderIds': <String, Object?>{},
      'Studios': <Object?>[],
      'Taglines': null,
    });
    expect(item.providerIds, isEmpty);
    expect(item.officialRating, isNull);
    expect(item.communityRating, isNull);
    expect(item.studios, isEmpty);
    expect(item.taglines, isEmpty);
    expect(item.duration, isNull);
  });

  test('the provider ids read as a map', () {
    final ids = JellyfinItem.fromJson({
      'Id': 'x',
      'ProviderIds': {'Imdb': 'tt1', 'Tmdb': '2', 'Tvdb': null},
    }).providerIds;
    expect(ids['Tmdb'], '2');
    expect(ids['Tvdb'], isNull);
    expect(ids, hasLength(2));
    expect(ids.containsKey('Imdb'), isTrue);
    expect(ids.containsKey('Tvdb'), isFalse);
    expect(ids.values, ['tt1', '2']);
    expect('$ids', '{Imdb: tt1, Tmdb: 2}');
    expect(() => ids['a'] = 'b', throwsUnsupportedError);
  });

  test('a source and its streams', () {
    final source = JellyfinItem.fromJson(_movie()).mediaSources.single;
    expect(source.name, 'Director cut');
    expect(source.defaultAudioStreamIndex, 1);
    expect(source.defaultSubtitleStreamIndex, 2);
    final [video, audio, subtitle] = source.mediaStreams;
    expect((video.width, video.height, video.videoRange), (3840, 2160, 'HDR'));
    expect(video.isForced, isFalse);
    expect(video.isExternal, isFalse);
    expect(video.isHearingImpaired, isFalse);
    expect(audio.displayTitle, 'English - AC3 - 5.1');
    expect(audio.channelLayout, '5.1');
    expect(audio.videoRange, isNull, reason: 'the server sent Unknown');
    expect(subtitle.isForced, isTrue);
    expect(subtitle.isExternal, isTrue);
    expect(subtitle.isHearingImpaired, isTrue);
  });

  test('the user data', () {
    final data = JellyfinItem.fromJson(_movie()).userData!;
    expect(data.unplayedItemCount, 3);
    expect(data.position, const Duration(minutes: 1));
    expect(data.copyWith(isFavorite: true).unplayedItemCount, 3);
    expect(data.copyWith(unplayedItemCount: 2).unplayedItemCount, 2);
    expect(data.toJson()['UnplayedItemCount'], 3);
  });

  for (final keep in [false, true]) {
    test('withUserData keeps them with keepRaw $keep', () {
      JellyfinClient.keepRaw = keep;
      addTearDown(() => JellyfinClient.keepRaw = false);
      final item = JellyfinItem.fromJson(_movie());
      final shown = item.withUserData(
        item.userData!.copyWith(isFavorite: true, unplayedItemCount: 2),
      );
      expectMovie(shown);
      expect(shown.mediaSources, same(item.mediaSources));
      expect(shown.userData!.unplayedItemCount, 2);
      if (keep) {
        expectMovie(JellyfinItem.fromJson(shown.raw!));
        expect((shown.raw!['UserData']! as Map)['UnplayedItemCount'], 2);
      } else {
        expect(shown.raw, isNull);
      }
    });
  }

  group('a session', () {
    test('that plays', () {
      final session = JellyfinSession.fromJson({
        'Id': 's',
        'PlayState': {
          'PositionTicks': 300000000,
          'IsPaused': true,
          'IsMuted': true,
          'VolumeLevel': 40,
        },
      });
      expect(session.position, const Duration(seconds: 30));
      expect(session.isPaused, isTrue);
      expect(session.isMuted, isTrue);
      expect(session.volumeLevel, 40);
      expect(session.playState!['VolumeLevel'], 40);
    });

    test('that does not', () {
      final session = JellyfinSession.fromJson({'Id': 's'});
      expect(session.position, isNull);
      expect(session.isPaused, isFalse);
      expect(session.isMuted, isFalse);
      expect(session.volumeLevel, isNull);
    });
  });

  test('toString names the thing', () {
    expect(
      '${JellyfinView.fromJson({'Id': 'v', 'Name': 'Music', 'CollectionType': 'music'})}',
      'JellyfinView(music v, Music)',
    );
    expect(
      '${JellyfinSearchHint.fromJson({'Id': 'h', 'Name': 'Song', 'Type': 'Audio'})}',
      'JellyfinSearchHint(Audio h, Song)',
    );
    expect(
      '${JellyfinItem.fromJson(_movie()).userData}',
      'JellyfinUserData(played: false, playCount: 1, isFavorite: false, '
          'position: 0:01:00.000000)',
    );
  });

  test('-1, how the server says no stream, reads as null', () {
    final source = JellyfinMediaSource.fromJson(const {
      'Id': 's',
      'DefaultAudioStreamIndex': -1,
      'DefaultSubtitleStreamIndex': -1,
    });
    expect(source.defaultAudioStreamIndex, isNull);
    expect(source.defaultSubtitleStreamIndex, isNull);
  });
}
