// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// The options several methods share, and the parameters whose sending is
/// more than a copy. That each one has the right name is
/// `spec_contract_test.dart`.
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

  Map<String, String> query(String url) => Uri.parse(url).queryParameters;
  Map<String, Object?> body() => adapter.last!.json! as Map<String, Object?>;

  group('JellyfinItemCriteria', () {
    test('sends what is set and nothing else', () async {
      await jf.items.list();
      final plain = adapter.query;
      await jf.items.list(
        criteria: JellyfinItemCriteria(
          minCommunityRating: 7.5,
          hasSubtitles: false,
          seriesStatus: const [JellyfinSeriesStatus.ended],
          audioLanguages: const ['eng', 'ita'],
          minPremiereDate: DateTime.utc(2020, 5, 17),
        ),
      );
      expect(adapter.query, {
        ...plain,
        'minCommunityRating': ['7.5'],
        'hasSubtitles': ['false'],
        'seriesStatus': ['Ended'],
        'audioLanguages': ['eng', 'ita'],
        'minPremiereDate': ['2020-05-17T00:00:00.000Z'],
      });
    });

    test('count narrows by it too', () async {
      await jf.items.count(criteria: const JellyfinItemCriteria(is4K: true));
      expect(adapter.query['is4K'], ['true']);
      expect(adapter.query['limit'], ['0']);
    });

    test('a local date goes as the same instant in UTC', () async {
      final at = DateTime(2024, 1, 2, 3, 4);
      await jf.items.list(criteria: JellyfinItemCriteria(minDateLastSaved: at));
      final sent = adapter.query['minDateLastSaved']!.single;
      expect(sent, endsWith('Z'));
      expect(DateTime.parse(sent).isAtSameMomentAs(at), isTrue);
    });
  });

  group('JellyfinTranscodeOptions', () {
    const options = JellyfinTranscodeOptions(
      level: '41',
      audioChannels: 6,
      segmentLength: 10,
      minSegments: 2,
      enableMpegtsM2TsMode: true,
      alwaysBurnInSubtitleWhenTranscoding: true,
      transcodeReasons: ['VideoCodecNotSupported', 'VideoLevelNotSupported'],
    );
    const everywhere = {
      'AudioChannels': '6',
      'TranscodeReasons': 'VideoCodecNotSupported,VideoLevelNotSupported',
    };

    /// What [options] adds to the URL [build] makes.
    Map<String, String> added(
      String Function(JellyfinTranscodeOptions options) build,
    ) {
      final before = query(build(const JellyfinTranscodeOptions()));
      return {
        for (final e in query(build(options)).entries)
          if (!before.containsKey(e.key)) e.key: e.value,
      };
    }

    test('each route gets only what it reads', () {
      expect(added((o) => jf.videos.streamUrl(itemId: 'v', options: o).$1), {
        ...everywhere,
        'Level': '41',
        'EnableMpegtsM2TsMode': 'true',
      });
      for (final build in [
        (JellyfinTranscodeOptions o) =>
            jf.hls.videoMasterUrl(itemId: 'v', options: o),
        (JellyfinTranscodeOptions o) =>
            jf.hls.videoVariantUrl(itemId: 'v', options: o),
      ]) {
        expect(added(build), {
          ...everywhere,
          'Level': '41',
          'SegmentLength': '10',
          'AlwaysBurnInSubtitleWhenTranscoding': 'true',
        });
      }
      expect(added((o) => jf.hls.videoLiveUrl(itemId: 'v', options: o)), {
        ...everywhere,
        'Level': '41',
        'SegmentLength': '10',
        'MinSegments': '2',
        'AlwaysBurnInSubtitleWhenTranscoding': 'true',
      });
      for (final build in [
        (JellyfinTranscodeOptions o) =>
            jf.hls.audioMasterUrl(itemId: 'a', options: o),
        (JellyfinTranscodeOptions o) =>
            jf.hls.audioVariantUrl(itemId: 'a', options: o),
      ]) {
        expect(added(build), {
          ...everywhere,
          'SegmentLength': '10',
          'MinSegments': '2',
        });
      }
      expect(
        added(
          (o) => jf.audio
              .transcodedStreamUrl(
                itemId: 'a',
                audioCodec: 'aac',
                container: 'm4a',
                playSessionId: 'p',
                options: o,
              )
              .$1,
        ),
        everywhere,
      );
    });

    test('the parameter of the method wins, and params over both', () {
      String url({int? channels, Map<String, String> params = const {}}) =>
          jf.hls.audioVariantUrl(
            itemId: 'a',
            audioChannels: channels,
            options: options,
            params: params,
          );
      expect(query(url())['AudioChannels'], '6');
      expect(query(url(channels: 2))['AudioChannels'], '2');
      expect(
        query(
          url(channels: 2, params: {'AudioChannels': '1'}),
        )['AudioChannels'],
        '1',
      );
    });
  });

  group('playback reports', () {
    test('progress says that the player can seek', () async {
      await jf.playback.progress(
        itemId: 't',
        position: Duration.zero,
        isPaused: false,
      );
      // Left out, Jellyfin 12.4 marks the session as one that cannot.
      expect(body()['CanSeek'], isTrue);
      await jf.playback.progress(
        itemId: 't',
        position: Duration.zero,
        isPaused: false,
        canSeek: false,
      );
      expect(body()['CanSeek'], isFalse);
    });

    test('stopped carries the failure and the queue', () async {
      await jf.playback.stopped(itemId: 't', position: Duration.zero);
      expect(body(), {'ItemId': 't', 'PositionTicks': 0});
      await jf.playback.stopped(
        itemId: 't',
        position: Duration.zero,
        failed: true,
        nowPlayingQueue: const [
          JellyfinQueueItem(itemId: 'a', playlistItemId: 'q1'),
          JellyfinQueueItem(itemId: 'b'),
        ],
      );
      expect(body()['Failed'], isTrue);
      expect(body()['NowPlayingQueue'], [
        {'Id': 'a', 'PlaylistItemId': 'q1'},
        {'Id': 'b'},
      ]);
    });
  });

  group('timers', () {
    test('an empty answer or a 404 is no timer', () async {
      adapter.respond = (_) => CannedResponse(200, const []);
      expect(await jf.liveTv.timer(timerId: 'x'), isNull);
      adapter.respond = (_) => CannedResponse(404, utf8.encode('""'));
      expect(await jf.liveTv.seriesTimer(timerId: 'x'), isNull);
    });

    test('a timer goes back whole to its own route', () async {
      adapter.respond = (_) =>
          CannedResponse.json({'Id': 't1', 'Name': 'News', 'PrePadding': 0});
      expect((await jf.liveTv.timer(timerId: 't1'))!.name, 'News');
      await jf.liveTv.updateTimer(timerId: 't1', body: {'Id': 't1'});
      expect(adapter.last!.method, 'POST');
      expect(adapter.path, '/LiveTv/Timers/t1');
      await jf.liveTv.updateSeriesTimer(timerId: 's1', body: {'Id': 's1'});
      expect(adapter.path, '/LiveTv/SeriesTimers/s1');
      expect(body(), {'Id': 's1'});
    });
  });

  test('a position moves on with each group of ids', () async {
    await jf.playlists.addItems(
      playlistId: 'p',
      itemIds: [for (var i = 0; i < 250; i++) '$i'],
      position: 3,
    );
    expect(
      [
        for (final r in adapter.requests)
          (
            r.uri.queryParametersAll['ids']!.length,
            r.uri.queryParameters['position'],
          ),
      ],
      [(100, '3'), (100, '103'), (50, '203')],
    );
    adapter.requests.clear();
    await jf.playlists.addItems(playlistId: 'p', itemIds: ['a']);
    expect(adapter.query, isNot(contains('position')));
  });

  test('a playlist is shared when it is made, or later', () async {
    adapter.respond = (_) => CannedResponse.json({'Id': 'p'});
    const bob = JellyfinPlaylistUserPermission(userId: 'bob', canEdit: true);
    await jf.playlists.create(name: 'n', users: const [bob]);
    expect(body()['Users'], [
      {'UserId': 'bob', 'CanEdit': true},
    ]);
    await jf.playlists.update(playlistId: 'p', users: const []);
    expect(body(), {'Users': <Object?>[]});
  });

  test('a foreground layer that is not finite is refused', () {
    expect(
      () => jf.images.url(itemId: 'i', foregroundLayer: double.nan),
      throwsArgumentError,
    );
    expect(
      query(jf.images.genreImageUrl(genreName: 'g', foregroundLayer: 0.5)),
      {'foregroundLayer': '0.5'},
    );
  });
}
