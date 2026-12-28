// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

@Tags(['integration'])
@TestOn('vm')
library;

import 'dart:convert';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:test/test.dart';

import '_fixture.dart';

/// Jellyfin answers 200 to a filter it does not read, with everything in it.
/// So each check here looks at what the answer holds, on the films, shows
/// and TV guide of `_video_seed.dart`.
void main() {
  group('parameters change the answer', skip: bootstrapSkipReason, () {
    late JellyfinClient jf;
    late JellyfinItem rich;

    setUpAll(() async {
      JellyfinClient.keepRaw = true;
      jf = jellyfinFromCache();
      if (bootstrapSkipReason != null) return;
      final films = await jf.items.list(
        includeItemTypes: const [JellyfinItemKind.movie],
        searchTerm: 'Rich Movie',
      );
      rich = films.items.single;
    });

    tearDownAll(() {
      JellyfinClient.keepRaw = false;
      jf.close();
    });

    Future<List<String>> names(
      JellyfinItemKind kind,
      JellyfinItemCriteria criteria, {
      List<String> personIds = const [],
    }) async {
      final page = await jf.items.list(
        includeItemTypes: [kind],
        sortBy: const [JellyfinSortField.sortName],
        personIds: personIds,
        criteria: criteria,
      );
      // The same filters give the same number.
      expect(
        await jf.items.count(
          includeItemTypes: [kind],
          personIds: personIds,
          criteria: criteria,
        ),
        page.items.length,
      );
      // Without an `.nfo` the year stays in the name.
      return [for (final i in page.items) i.name.replaceAll(' (2020)', '')];
    }

    test('criteria on films', () async {
      // Two films: Rich Movie has everything, Test Movie nothing.
      const onlyRich = ['Rich Movie'], onlyTest = ['Test Movie'];
      final cases = <JellyfinItemCriteria, List<String>>{
        const JellyfinItemCriteria(): [...onlyRich, ...onlyTest],
        const JellyfinItemCriteria(minCommunityRating: 8): onlyRich,
        const JellyfinItemCriteria(minCommunityRating: 9): [],
        const JellyfinItemCriteria(hasOfficialRating: true): onlyRich,
        const JellyfinItemCriteria(hasOfficialRating: false): onlyTest,
        // A film without a rating passes.
        const JellyfinItemCriteria(minOfficialRating: 'R'): onlyTest,
        const JellyfinItemCriteria(hasSubtitles: true): onlyRich,
        const JellyfinItemCriteria(hasSubtitles: false): onlyTest,
        const JellyfinItemCriteria(hasTrailer: true): onlyRich,
        const JellyfinItemCriteria(hasThemeSong: true): onlyRich,
        const JellyfinItemCriteria(hasOverview: true): onlyRich,
        const JellyfinItemCriteria(hasImdbId: true): onlyRich,
        const JellyfinItemCriteria(hasTmdbId: true): onlyRich,
        const JellyfinItemCriteria(hasTvdbId: true): [],
        const JellyfinItemCriteria(isHd: true): onlyRich,
        const JellyfinItemCriteria(is4K: true): [],
        const JellyfinItemCriteria(is3D: true): [],
        const JellyfinItemCriteria(isLocked: true): [],
        const JellyfinItemCriteria(minWidth: 1000): onlyRich,
        const JellyfinItemCriteria(maxWidth: 1000): onlyTest,
        const JellyfinItemCriteria(minHeight: 700): onlyRich,
        const JellyfinItemCriteria(maxHeight: 700): onlyTest,
        const JellyfinItemCriteria(audioLanguages: ['ita']): onlyRich,
        const JellyfinItemCriteria(audioLanguages: ['deu']): [],
        const JellyfinItemCriteria(subtitleLanguages: ['eng']): onlyRich,
        const JellyfinItemCriteria(subtitleLanguages: ['deu']): [],
        JellyfinItemCriteria(maxPremiereDate: DateTime.utc(2011)): onlyRich,
        JellyfinItemCriteria(minPremiereDate: DateTime.utc(2030)): [],
        JellyfinItemCriteria(minDateLastSaved: DateTime.utc(2100)): [],
        const JellyfinItemCriteria(person: 'Test Actor'): onlyRich,
        const JellyfinItemCriteria(
          person: 'Test Actor',
          personTypes: ['Actor'],
        ): onlyRich,
        const JellyfinItemCriteria(
          person: 'Test Actor',
          personTypes: ['Director'],
        ): [],
        const JellyfinItemCriteria(nameStartsWithOrGreater: 'S'): onlyTest,
        const JellyfinItemCriteria(nameLessThan: 'S'): onlyRich,
        const JellyfinItemCriteria(videoTypes: [JellyfinVideoType.dvd]): [],
        const JellyfinItemCriteria(
          locationTypes: [JellyfinLocationType.virtual],
        ): [],
      };
      final wrong = <String>[];
      var i = 0;
      for (final MapEntry(key: criteria, value: expected) in cases.entries) {
        final got = await names(JellyfinItemKind.movie, criteria);
        if (got.join() != expected.join()) {
          wrong.add('case $i: expected $expected, got $got');
        }
        i++;
      }
      expect(wrong, isEmpty);
    });

    test('criteria on series and episodes', () async {
      expect(
        await names(
          JellyfinItemKind.series,
          const JellyfinItemCriteria(
            seriesStatus: [JellyfinSeriesStatus.ended],
          ),
        ),
        ['Ended Show'],
      );
      expect(
        await names(
          JellyfinItemKind.episode,
          const JellyfinItemCriteria(indexNumber: 2, parentIndexNumber: 1),
        ),
        hasLength(1),
      );
      final series = (await jf.items.list(
        includeItemTypes: const [JellyfinItemKind.series],
        searchTerm: 'Running Show',
      )).items.single;
      final episodes = (await jf.items.list(
        parentId: series.id,
        includeItemTypes: const [JellyfinItemKind.episode],
        sortBy: const [JellyfinSortField.indexNumber],
      )).items;
      final near = await jf.items.list(
        parentId: series.id,
        includeItemTypes: const [JellyfinItemKind.episode],
        sortBy: const [JellyfinSortField.indexNumber],
        criteria: JellyfinItemCriteria(adjacentTo: episodes.first.id),
      );
      expect(near.items.map((e) => e.id), [episodes[0].id, episodes[1].id]);
    });

    test('streaming options reach the playlist', () async {
      Future<String> read(String url) async =>
          utf8.decode((await jf.requestBytes(url)).data!);
      Future<int> segments(int? seconds) async {
        final playlist = await read(
          jf.hls.videoVariantUrl(
            itemId: rich.id,
            mediaSourceId: rich.id,
            videoCodec: 'h264',
            audioCodec: 'aac',
            videoBitRate: 500000,
            playSessionId: 'segments-$seconds',
            options: JellyfinTranscodeOptions(segmentLength: seconds),
          ),
        );
        return '#EXTINF'.allMatches(playlist).length;
      }

      // A film of 400 seconds.
      expect(await segments(10), closeTo(40, 2));
      expect(await segments(5), closeTo(80, 2));

      Future<String> master(JellyfinTranscodeOptions options) => read(
        jf.hls.videoMasterUrl(
          itemId: rich.id,
          videoCodec: 'h264',
          audioCodec: 'aac',
          videoBitRate: 500000,
          playSessionId: 'master',
          options: options,
        ),
      );
      // Baseline is profile 42E0, and level 3.0 is 1E.
      expect(
        await master(
          const JellyfinTranscodeOptions(profile: 'baseline', level: '30'),
        ),
        contains('avc1.42E01E'),
      );
      expect(
        await master(const JellyfinTranscodeOptions()),
        isNot(contains('avc1.42E01E')),
      );
      for (final session in const ['segments-10', 'segments-5', 'master']) {
        await jf.request<void>(
          '/Videos/ActiveEncodings',
          method: 'DELETE',
          queryParameters: {
            'deviceId': jf.credentials.deviceId,
            'playSessionId': session,
          },
        );
      }
    });

    test('a report shows on the session, and a failure keeps the '
        'position', () async {
      Future<JellyfinSession> session() async =>
          (await jf.sessions.list(deviceId: jf.credentials.deviceId)).single;
      Future<int?> resumeAt() async => (await jf.items.byId(
        itemId: rich.id,
      ))!.userData?.playbackPositionTicks;

      await jf.playback.start(itemId: rich.id, audioStreamIndex: 2);
      await jf.playback.progress(
        itemId: rich.id,
        position: const Duration(seconds: 120),
        isPaused: false,
        audioStreamIndex: 2,
        subtitleStreamIndex: 3,
        playlistItemId: 'entry-7',
      );
      final state = (await session()).raw!['PlayState']! as Map;
      expect(state['CanSeek'], isTrue);
      expect(state['AudioStreamIndex'], 2);
      expect(state['SubtitleStreamIndex'], 3);
      expect((await session()).playlistItemId, 'entry-7');

      await jf.playback.stopped(
        itemId: rich.id,
        position: Duration.zero,
        failed: true,
        nowPlayingQueue: [JellyfinQueueItem(itemId: rich.id)],
      );
      expect((await session()).raw!['NowPlayingQueue'], hasLength(1));
      final kept = await resumeAt();
      await jf.playback.stopped(itemId: rich.id, position: Duration.zero);
      expect(await resumeAt(), 0);
      expect(kept, isNot(0));
    });

    test('live TV filters and timers', () async {
      final airing = await jf.liveTv.programs(isAiring: true);
      expect(airing.items, hasLength(2));
      final sports = await jf.liveTv.programs(isSports: true, hasAired: false);
      expect(sports.items, isNotEmpty);
      expect(sports.items.every((p) => p.name.startsWith('Sports')), isTrue);
      final uncounted = await jf.liveTv.programs(
        limit: 1,
        enableTotalRecordCount: false,
      );
      expect(uncounted.totalRecordCount, lessThan(2));

      final program = sports.items.last;
      final defaults = await jf.liveTv.defaultTimer(programId: program.id);
      await jf.liveTv.createTimer(body: defaults.raw);
      final made = (await jf.liveTv.timers()).items.firstWhere(
        (t) => t.programId == program.id,
      );
      addTearDown(() => jf.liveTv.deleteTimer(timerId: made.id));
      final timer = await jf.liveTv.timer(timerId: made.id);
      expect(timer!.name, program.name);
      await jf.liveTv.updateTimer(
        timerId: made.id,
        body: {...timer.raw!, 'PrePaddingSeconds': 120},
      );
      final changed = await jf.liveTv.timer(timerId: made.id);
      expect(changed!.raw!['PrePaddingSeconds'], 120);
      expect(await jf.liveTv.timer(timerId: 'none'), isNull);

      final show = (await jf.liveTv.programs(
        isSeries: true,
        hasAired: false,
      )).items.last;
      final rule = await jf.liveTv.defaultTimer(programId: show.id);
      await jf.liveTv.createSeriesTimer(body: rule.raw);
      final all = (await jf.liveTv.seriesTimers()).items;
      final id = all.last.id;
      addTearDown(() => jf.liveTv.deleteSeriesTimer(timerId: id));
      final series = await jf.liveTv.seriesTimer(timerId: id);
      await jf.liveTv.updateSeriesTimer(
        timerId: id,
        body: {...series!.raw, 'KeepUpTo': 3},
      );
      expect((await jf.liveTv.seriesTimer(timerId: id))!.raw['KeepUpTo'], 3);
      expect(await jf.liveTv.seriesTimer(timerId: 'none'), isNull);
    });

    test('the activity log narrows and sorts', () async {
      final all = await jf.activityLog.entries(limit: 500);
      expect(all.items, isNotEmpty);
      final type = all.items.first.type;
      final some = await jf.activityLog.entries(limit: 500, type: type);
      expect(some.items.map((e) => e.type).toSet(), {type});
      expect(
        (await jf.activityLog.entries(maxDate: DateTime.utc(2000))).items,
        isEmpty,
      );
      final oldest = await jf.activityLog.entries(
        limit: 1,
        sortBy: const [JellyfinActivitySortField.dateCreated],
      );
      expect(oldest.items.single.id, isNot(all.items.first.id));
    });

    test('playlist entries go in at a position', () async {
      final tracks = await jf.items.list(
        includeItemTypes: const [JellyfinItemKind.audio],
        limit: 3,
      );
      final [a, b, c] = [for (final t in tracks.items) t.id];
      final list = await jf.playlists.create(
        name: 'Position ${DateTime.now().millisecondsSinceEpoch}',
        itemIds: [a, b],
      );
      addTearDown(() => jf.playlists.delete(playlistId: list.id));
      await jf.playlists.addItems(
        playlistId: list.id,
        itemIds: [c],
        position: 0,
      );
      final items = await jf.playlists.items(playlistId: list.id);
      expect(items.items.map((i) => i.id), [c, a, b]);
    });

    test('an album at a position keeps the groups after it in order', () async {
      final album = (await jf.items.list(
        includeItemTypes: const [JellyfinItemKind.musicAlbum],
        limit: 1,
      )).items.single;
      final songs = [
        for (final t in (await jf.items.list(
          parentId: album.id,
          includeItemTypes: const [JellyfinItemKind.audio],
          sortBy: const [
            JellyfinSortField.parentIndexNumber,
            JellyfinSortField.indexNumber,
          ],
        )).items)
          t.id,
      ];
      expect(songs.length, greaterThan(1));
      final last = songs.last;
      final list = await jf.playlists.create(
        name: 'Album position ${DateTime.now().millisecondsSinceEpoch}',
        itemIds: [last],
      );
      addTearDown(() => jf.playlists.delete(playlistId: list.id));
      final more = List.filled(150, songs.first);
      await jf.playlists.addItems(
        playlistId: list.id,
        itemIds: [album.id, ...more],
        position: 0,
      );
      final items = await jf.playlists.items(playlistId: list.id);
      expect([for (final i in items.items) i.id], [...songs, ...more, last]);
    });

    test('resume and latest narrow', () async {
      await jf.playback.stopped(
        itemId: rich.id,
        position: const Duration(seconds: 120),
      );
      addTearDown(
        () => jf.playback.stopped(itemId: rich.id, position: Duration.zero),
      );
      Future<List<String>> row({
        List<JellyfinItemKind> only = const [],
        String? search,
      }) async => [
        for (final i in (await jf.items.resume(
          includeItemTypes: only,
          searchTerm: search,
        )).items)
          i.id,
      ];
      expect(await row(), contains(rich.id));
      expect(await row(only: const [JellyfinItemKind.episode]), isEmpty);
      expect(await row(search: 'nothing like it'), isEmpty);

      final grouped = await jf.items.latest(
        includeItemTypes: const [JellyfinItemKind.audio],
      );
      final apart = await jf.items.latest(
        includeItemTypes: const [JellyfinItemKind.audio],
        groupItems: false,
      );
      expect(grouped.length, lessThan(apart.length));
    });
  });
}
