// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

@Tags(['integration'])
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_jellyfin/io.dart';
import 'package:test/test.dart';

import '_fixture.dart';

/// The 0.3 music surface against a live server seeded by `bootstrap.dart`
/// (one music library: one album, three tracks in two genres). Each test
/// leaves the server as it found it.
void main() {
  setUpAll(() => JellyfinClient.keepRaw = true);

  group('Jellyfin music surface', () {
    late JellyfinClient jf;
    late String musicId;
    late JellyfinItem album;
    late List<JellyfinItem> tracks;

    setUpAll(() async {
      jf = jellyfinFromCache();
      if (bootstrapSkipReason != null) return;
      final views = await jf.library.userViews();
      musicId = views.firstWhere((v) => v.isMusic).id;
      album = (await jf.items.list(
        parentId: musicId,
        includeItemTypes: const [JellyfinItemKind.musicAlbum],
        fields: JellyfinItemsApi.browseFields,
      )).items.first;
      tracks = (await jf.items.list(
        parentId: album.id,
        includeItemTypes: const [JellyfinItemKind.audio],
        fields: JellyfinItemsApi.musicFields,
        sortBy: const [JellyfinSortField.indexNumber],
      )).items;
    });

    test('JellyfinPaging walks the tracks two at a time', () async {
      var requests = 0;
      final all = await JellyfinPaging.items((start, size) async {
        requests++;
        return (await jf.items.list(
          parentId: album.id,
          includeItemTypes: const [JellyfinItemKind.audio],
          sortBy: const [JellyfinSortField.indexNumber],
          enableTotalRecordCount: false,
          startIndex: start,
          limit: size,
        )).items;
      }, pageSize: 2).toList();
      expect(all.map((t) => t.id), tracks.map((t) => t.id));
      expect(requests, 2);
    });

    test('server and housekeeping answers are typed', () async {
      final counts = await jf.library.counts();
      expect(counts.songCount, tracks.length);
      expect(counts.albumCount, greaterThanOrEqualTo(1));

      final tasks = await jf.scheduledTasks.list();
      final norm = tasks.firstWhere((t) => t.key == 'AudioNormalization');
      expect(norm.id, isNotEmpty);
      expect((await jf.scheduledTasks.byId(taskId: norm.id))!.key, norm.key);

      // Devices are the ones that hold access tokens: the cached token was
      // issued to the bootstrap's device, not to this client's.
      final devices = await jf.devices.list();
      expect(devices, isNotEmpty);
      expect(devices.every((d) => d.id.isNotEmpty), isTrue);

      final log = await jf.activityLog.entries(limit: 5);
      expect(log.totalRecordCount, greaterThan(0));
      expect(log.items.first.type, isNotEmpty);

      final images = await jf.images.listItemImages(itemId: album.id);
      if (album.primaryImageTag != null) {
        final primary = images.firstWhere((i) => i.type == 'Primary');
        expect(primary.tag, album.primaryImageTag);
        expect(primary.width, greaterThan(0));
      }
      expect(
        await jf.lyrics.searchRemote(itemId: tracks.first.id),
        isA<List<JellyfinRemoteLyric>>(),
      );
      expect(await jf.syncPlay.list(), isA<List<JellyfinSyncPlayGroup>>());
    });

    /// The library's music genres that a seed track carries. A fresh
    /// server also lists the genres its metadata providers gave the seed
    /// artist ("Acid Jazz", from a MusicBrainz match on the name), which
    /// no track has.
    Future<List<JellyfinItem>> trackGenres() async {
      final scoped = await jf.genres.list(parentId: musicId);
      final audio = await jf.items.list(
        includeItemTypes: const [JellyfinItemKind.audio],
        fields: JellyfinItemsApi.browseFields,
      );
      final onTracks = {for (final t in audio.items) ...t.genres};
      final seeded = [
        for (final g in scoped.items)
          if (onTracks.contains(g.name)) g,
      ];
      expect(seeded, isNotEmpty, reason: 'no seed track genre in $onTracks');
      return seeded;
    }

    test('/Genres scoped to the library answers the MusicGenre ids', () async {
      final genres = await jf.genres.list(parentId: musicId);
      expect(genres.items.map((g) => g.type).toSet(), {'MusicGenre'});
      final seeded = await trackGenres();
      final all = await jf.items.count(
        includeItemTypes: const [JellyfinItemKind.audio],
      );
      for (final g in seeded) {
        final inGenre = await jf.items.list(
          includeItemTypes: const [JellyfinItemKind.audio],
          genreIds: [g.id],
          fields: JellyfinItemsApi.browseFields,
        );
        expect(inGenre.items, isNotEmpty, reason: g.name);
        expect(inGenre.totalRecordCount, lessThan(all), reason: g.name);
        expect(
          inGenre.items.every((t) => t.genres.contains(g.name)),
          isTrue,
          reason: g.name,
        );
      }
    });

    test(
      'items carry genre and artist ids; entry ids are item ids on 12.2',
      () async {
        final t = tracks.first;
        expect(t.genreItems, isNotEmpty);
        expect(t.genreItems.map((g) => g.name), t.genres);
        expect(t.albumArtistItems.single.name, t.albumArtists.single);
        expect(t.albumArtistItems.single.id, isNotEmpty);

        final playlist = await jf.playlists.create(
          name: 'IT probe entries',
          itemIds: [t.id, t.id, tracks[1].id],
        );
        try {
          final entries = await jf.playlists.items(playlistId: playlist.id);
          expect(entries.items, hasLength(3));
          expect(entries.items.every((e) => e.playlistItemId != null), isTrue);
          // Pinned server behaviour (12.2): the entry id is the item id, so
          // removing it removes both copies. If this starts failing, the
          // server gained real entry ids — revisit the docs.
          expect(entries.items.first.playlistItemId, t.id);
          await jf.playlists.removeItems(
            playlistId: playlist.id,
            entryIds: [entries.items.first.playlistItemId!],
          );
          final left = await jf.playlists.items(playlistId: playlist.id);
          expect(left.items.map((e) => e.id), [tracks[1].id]);
        } finally {
          await jf.playlists.delete(playlistId: playlist.id);
        }
      },
    );

    test(
      'instant mix from a scoped genre id answers that genre\'s tracks',
      () async {
        final genre = (await trackGenres()).first;
        expect(genre.type, 'MusicGenre');
        final mix = await jf.instantMix.fromItem(
          itemId: genre.id,
          limit: 50,
          fields: JellyfinItemsApi.browseFields,
        );
        expect(mix.items, isNotEmpty);
        expect(mix.items.every((i) => i.isAudio), isTrue);
        expect(mix.items.every((i) => i.genres.contains(genre.name)), isTrue);
      },
    );

    test('an unscoped genre id filters, but seeds an empty mix', () async {
      // Pinned server behaviour (12.2): without parentId, /Genres and
      // /Genres/{name} answer the generic Genre item, not the MusicGenre
      // one. If the mix stops being empty, revisit JellyfinGenresApi.
      final music = (await trackGenres()).first;
      // By name first: on a fresh server the unscoped list has no Genre
      // item for a music genre until /Genres/{name} was asked for it once
      // (12.4: the lookup creates the item).
      final byName = await jf.genres.byName(name: music.name);
      final unscoped = (await jf.genres.list(
        includeItemTypes: const [
          JellyfinItemKind.musicAlbum,
          JellyfinItemKind.audio,
        ],
      )).items.firstWhere((g) => g.name == music.name);
      expect(unscoped.type, 'Genre');
      expect(byName!.id, unscoped.id);
      expect(unscoped.id, isNot(music.id));

      final filtered = await jf.items.count(
        includeItemTypes: const [JellyfinItemKind.audio],
        genreIds: [unscoped.id],
      );
      expect(
        filtered,
        await jf.items.count(
          includeItemTypes: const [JellyfinItemKind.audio],
          genreIds: [music.id],
        ),
      );
      final mix = await jf.instantMix.fromItem(itemId: unscoped.id);
      expect(mix.items, isEmpty);

      final exact = await jf.genres.musicGenre(
        name: music.name.toUpperCase(),
        parentId: musicId,
      );
      expect(exact!.id, music.id);
      expect(
        await jf.genres.musicGenre(name: 'no such genre', parentId: musicId),
        isNull,
      );
    });

    test('a track carries its album cover version without any field', () async {
      final bare = await jf.items.list(
        parentId: album.id,
        includeItemTypes: const [JellyfinItemKind.audio],
        limit: 1,
      );
      final track = bare.items.single;
      if (album.primaryImageTag == null) {
        skipOrFailOnCi('the seeded album has no cover');
        return;
      }
      expect(track.artworkItemId, album.id);
      expect(track.artworkVersion, album.primaryImageTag);
    });

    test('maxWidth + format=Jpg come back as a fitted JPEG', () async {
      if (album.primaryImageTag == null) {
        skipOrFailOnCi('the seeded album has no cover');
        return;
      }
      final res = await jf.requestBytes(
        jf.images.url(
          itemId: album.id,
          tag: album.artworkVersion,
          maxWidth: 64,
          maxHeight: 64,
          quality: 85,
          format: JellyfinImagesApi.formatJpg,
        ),
      );
      expect(res.contentType, 'image/jpeg');
      final (w, h) = _jpegSize(res.data!);
      expect(w <= 64 && h <= 64, isTrue, reason: '${w}x$h');
      expect(w == 64 || h == 64, isTrue, reason: '${w}x$h');
    });

    test('enableTotalRecordCount: false counts only the page', () async {
      final counted = await jf.items.list(
        includeItemTypes: const [JellyfinItemKind.audio],
        limit: 1,
      );
      final uncounted = await jf.items.list(
        includeItemTypes: const [JellyfinItemKind.audio],
        limit: 1,
        enableTotalRecordCount: false,
      );
      expect(counted.totalRecordCount, tracks.length);
      expect(uncounted.totalRecordCount, 1);
    });

    test('downloadToFile writes the original file', () async {
      final t = tracks.first;
      final source = t.mediaSources.single;
      final (url, _) = jf.audio.directStreamUrl(itemId: t.id);
      final dir = await Directory.systemTemp.createTemp('jf_dl');
      try {
        final path = '${dir.path}/track.mp3';
        var calls = 0;
        final n = await jf.downloadToFile(
          url,
          path,
          onProgress: (_, _) => calls++,
        );
        expect(n, source.size);
        expect(await File(path).length(), source.size);
        expect(calls, greaterThan(0));
      } finally {
        await dir.delete(recursive: true);
      }
    });

    test('transcodedStreamUrl honours audioBitRate', () async {
      final t = tracks.first;
      final dir = await Directory.systemTemp.createTemp('jf_tc');
      try {
        Future<int> size(int bitRate) async {
          final (url, ext) = jf.audio.transcodedStreamUrl(
            itemId: t.id,
            audioCodec: 'aac',
            container: 'm4a',
            // Its own session: the server reuses a running transcode of
            // the same item, device and session.
            playSessionId: 'it-tc-$bitRate-${DateTime.now().microsecond}',
            audioBitRate: bitRate,
          );
          return jf.downloadToFile(url, '${dir.path}/$bitRate.$ext');
        }

        final low = await size(32000);
        final high = await size(256000);
        expect(low, greaterThan(0));
        expect(high, greaterThan(low * 3));
      } finally {
        await dir.delete(recursive: true);
      }
    });

    test('enhanced lyrics keep their word cues', () async {
      final track = tracks.first;
      final lrc = utf8.encode(
        '[00:01.00]<00:01.00>Hello <00:01.50>world<00:02.00>\n'
        '[00:02.50]second line\n',
      );
      try {
        await jf.lyrics.upload(
          itemId: track.id,
          fileName: 'probe.lrc',
          body: lrc,
        );
        // Right after an upload the server may answer 404 for a moment
        // while it re-attaches the file; the upload's own answer is the
        // lyric already.
        JellyfinLyrics? read;
        for (var i = 0; i < 20 && read == null; i++) {
          read = await jf.audio.lyrics(itemId: track.id);
          if (read == null) {
            await Future<void>.delayed(const Duration(milliseconds: 500));
          }
        }
        final lyrics = read!;
        expect(lyrics.lines.first.text, 'Hello world');
        if (!lyrics.hasCues) {
          markTestSkipped('this server parsed no word cues from the LRC');
          return;
        }
        expect(lyrics.lines.first.cues.map((c) => c.position), [0, 6]);
        expect(
          lyrics.toLrc(enhanced: true).split('\n').first,
          startsWith('[00:01.00]<00:01.00>Hello <00:01.50>world'),
        );
      } finally {
        await jf.lyrics.delete(itemId: track.id);
      }
    });

    test('an HLS transcode lands on this client\'s session', () async {
      final track = tracks.first;
      const ps = 'it-hls-probe';
      final url = jf.hls.audioVariantUrl(
        itemId: track.id,
        playSessionId: ps,
        audioCodec: 'aac',
        audioBitRate: 128000,
        maxStreamingBitrate: 128000,
        segmentContainer: 'ts',
        segmentLength: 6,
        minSegments: 1,
        enableAutoStreamCopy: false,
      );
      final playlist = await jf.request<String>(
        url,
        absoluteUrl: true,
        responseType: JellyfinResponseType.plain,
      );
      final segment = playlist.data!
          .split('\n')
          .firstWhere((l) => l.isNotEmpty && !l.startsWith('#'));
      await jf.requestBytes('/Audio/${track.id}/$segment', absoluteUrl: false);
      try {
        await jf.playback.start(
          itemId: track.id,
          playSessionId: ps,
          method: JellyfinPlayMethod.transcode,
        );
        await jf.playback.ping(playSessionId: ps);
        // The server attaches the job to the session within ~10 s.
        var attached = false;
        for (var i = 0; i < 20 && !attached; i++) {
          await Future<void>.delayed(const Duration(seconds: 1));
          final sessions = await jf.sessions.list(
            deviceId: jf.credentials.deviceId,
          );
          attached = sessions.any((s) => s.raw!['TranscodingInfo'] != null);
        }
        expect(
          attached,
          isTrue,
          reason: 'the job is filed under the auth header device id',
        );
      } finally {
        await jf.playback.stopped(
          itemId: track.id,
          position: Duration.zero,
          playSessionId: ps,
        );
      }
    });
  }, skip: bootstrapSkipReason);
}

/// Width and height from a JPEG's SOF marker.
(int, int) _jpegSize(List<int> b) {
  var i = 2;
  while (i + 9 < b.length) {
    if (b[i] != 0xFF) {
      i++;
      continue;
    }
    final marker = b[i + 1];
    final len = (b[i + 2] << 8) | b[i + 3];
    if (marker >= 0xC0 && marker <= 0xC3) {
      final h = (b[i + 5] << 8) | b[i + 6];
      final w = (b[i + 7] << 8) | b[i + 8];
      return (w, h);
    }
    i += 2 + len;
  }
  throw StateError('no SOF marker');
}
