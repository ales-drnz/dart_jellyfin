// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// Every operation, query parameter and body field of the pinned OpenAPI
/// document can be sent through a typed method, or is listed in
/// [_leftOut] with the reason it cannot.
///
/// The other direction, that nothing else is sent, is
/// `spec_contract_test.dart`.
@TestOn('vm')
library;

import 'package:test/test.dart';

import '_helpers/spec_calls.dart';
import '_helpers/spec_gaps.dart';

/// What no typed method sends, with why. A key is `METHOD /route` for an
/// operation, `METHOD /route ? name` for a query parameter and
/// `METHOD /route : Field` for a field of the body; `*` matches anything.
const _leftOut = <String, String>{
  // ─── Deprecated in the document ───────────────────────────────────
  'GET /Artists/{name}': 'deprecated: artists.byName',
  'GET /MusicGenres/InstantMix': 'deprecated: instantMix.fromItem',
  'GET /MusicGenres/{name}/InstantMix': 'deprecated: instantMix.fromItem',
  'GET /MusicGenres/{genreName}': 'deprecated: genres.musicGenre',
  'GET /Startup/Configuration': _deprecated,
  'POST /Startup/Configuration': _deprecated,
  'GET /Startup/FirstUser': 'deprecated: startup.firstUser',
  'POST /Startup/RemoteAccess': _deprecated,
  'GET /Trailers': 'deprecated: items.list; a 500 on 12.4.0',
  'POST /Items/{itemId}/PlaybackInfo ? *':
      'deprecated: the body carries all of them',
  'POST /Playlists ? *': 'deprecated: the body carries all of them',
  'GET /Videos/{routeItemId}/{routeMediaSourceId}/Subtitles/{routeIndex}/* ? itemId':
      _inThePath,
  'GET /Videos/{routeItemId}/{routeMediaSourceId}/Subtitles/{routeIndex}/* ? mediaSourceId':
      _inThePath,
  'GET /Videos/{routeItemId}/{routeMediaSourceId}/Subtitles/{routeIndex}/* ? index':
      _inThePath,
  'GET /Videos/{routeItemId}/{routeMediaSourceId}/Subtitles/{routeIndex}/* ? format':
      _inThePath,
  'GET /*/stream* ? deviceProfileId': _deprecated,
  'GET /*.m3u8 ? deviceprofileid': _deprecated,

  // ─── Twice in the document ────────────────────────────────────────
  'GET /LiveTv/Tuners/Discvover':
      'a misspelt twin of /LiveTv/Tuners/Discover, which is sent',
  'POST /LiveTv/Programs': 'the GET of the same route answers the same',
  'POST /LiveStreams/Open ? *': 'the body carries all of them',
  'GET /*/Images/{imageType} ? imageIndex':
      'the route that ends in /{imageIndex} is sent',
  'DELETE /Items/{itemId}/Images/{imageType} ? imageIndex':
      'the route that ends in /{imageIndex} is sent',
  'GET /Items ? excludeLocationTypes':
      'the server reads one value of it, Virtual, which locationTypes gives',
  'GET /Audio/{itemId}/stream ? *':
      'this form is for the file as it is; a conversion names its container, '
      'and goes to stream.{container}',
  'GET /Videos/{itemId}/stream ? container':
      'stream.{container} is sent with one',

  // ─── Ignored by the server ────────────────────────────────────────
  'GET /Items ? minCriticRating': _ignored,
  'GET /Artists* ? minCommunityRating': _ignored,
  'GET /Artists* ? person': _ignored,
  'GET /Artists* ? personIds': _ignored,
  'GET /Artists* ? personTypes': _ignored,
  'GET /Artists/{itemId}/Similar ? excludeArtistIds': _ignored,
  'GET /Movies/{itemId}/Similar ? excludeArtistIds': _noArtists,
  'GET /Shows/{itemId}/Similar ? excludeArtistIds': _noArtists,
  'GET /Trailers/{itemId}/Similar ? excludeArtistIds': _noArtists,
  'GET /Search/Hints ? is*':
      'true only for TV programmes, which this route never answers: with '
      'any of them the answer is empty',
  'GET /LiveTv/Channels ? isDisliked': _ignored,
  'GET /LiveTv/Recordings ? status': _ignored,
  'GET /LiveTv/Recordings ? isNews': _ignored,
  'GET /LiveTv/Recordings ? isLibraryItem': _ignored,
  'POST /Sessions/Playing* : Brightness': _nowhere,
  'POST /Sessions/Playing* : AspectRatio': _nowhere,
  'POST /Sessions/Playing* : PlaybackStartTimeTicks': _nowhere,
  'POST /Sessions/Playing : NowPlayingQueue': _queueOnStop,
  'POST /Sessions/Playing/Progress : NowPlayingQueue': _queueOnStop,
  'POST /Sessions/Playing/Stopped : NextMediaType': _nowhere,
  'POST /Users/Password : CurrentPassword':
      'the old hashed form of CurrentPw, which is sent',

  // ─── Written by the server ────────────────────────────────────────
  'POST /Sessions/Playing* : SessionId': _overwritten,
  'POST /Sessions/{sessionId}/Command : ControllingUserId': _overwritten,
  'GET /*/hls1/{playlistId}/{segmentId}.{container} ? *':
      'the server writes the address of a segment, with all it needs, in '
      'the playlist',

  // ─── Streams and playlists ────────────────────────────────────────
  'GET /*.m3u8 ? starttimeticks':
      'the server refuses every segment of a playlist asked for with it',
  'GET /*.m3u8 ? static': 'a playlist is always a conversion',
  'GET /*.m3u8 ? copytimestamps': 'a playlist always keeps the timestamps',
  'GET /*.m3u8 ? enablempegtsm2tsmode': _progressive,
  'GET /*.m3u8 ? params': _params,
  'GET /*/stream* ? params': _params,
  'GET /*.m3u8 ? streamoptions': _streamOptions,
  'GET /*/stream* ? streamOptions': _streamOptions,
  'GET /Videos/*.m3u8 ? context': _ignored,
  'GET /*/stream* ? context': _ignored,
  'GET /Videos/{itemId}/live.m3u8 ? tag': _ignored,
  'GET /Videos/{itemId}/live.m3u8 ? enablesubtitlesinmanifest': _ignored,
  'GET /Videos/*.m3u8 ? breakonnonkeyframes': _ignored,
  'GET /Videos/*.m3u8 ? minsegments':
      'the playlist lists the whole film at once: only live.m3u8 waits',
  'GET /*/stream* ? segmentContainer': _hls,
  'GET /*/stream* ? segmentLength': _hls,
  'GET /*/stream* ? minSegments': _hls,

  // ─── Audio routes ─────────────────────────────────────────────────
  // The document gives them every parameter of the video ones.
  'GET /Audio/*.m3u8 ? enableadaptivebitratestreaming':
      'only a video is listed at more than one bitrate',
  'GET /Audio/* ? tag': _ignored,
  'GET /Audio/* ? audioStreamIndex': _ignored,
  'GET /Audio/* ? maxAudioBitDepth': _ignored,
  'GET /Audio/* ? allowAudioStreamCopy': _ignored,
  'GET /Audio/* ? enableAutoStreamCopy': _ignored,
  'GET /Audio/* ? copyTimestamps': _ignored,
  'GET /Audio/* ? enableMpegtsM2TsMode': _video,
  'GET /Audio/* ? allowVideoStreamCopy': _video,
  'GET /Audio/* ? videoCodec': _video,
  'GET /Audio/* ? videoBitRate': _video,
  'GET /Audio/* ? videoStreamIndex': _video,
  'GET /Audio/* ? width': _video,
  'GET /Audio/* ? height': _video,
  'GET /Audio/* ? framerate': _video,
  'GET /Audio/* ? maxFramerate': _video,
  'GET /Audio/* ? profile': _video,
  'GET /Audio/* ? level': _video,
  'GET /Audio/* ? maxRefFrames': _video,
  'GET /Audio/* ? maxVideoBitDepth': _video,
  'GET /Audio/* ? requireAvc': _video,
  'GET /Audio/* ? requireNonAnamorphic': _video,
  'GET /Audio/* ? deInterlace': _video,
  'GET /Audio/* ? subtitleCodec': _video,
  'GET /Audio/* ? subtitleMethod': _video,
  'GET /Audio/* ? subtitleStreamIndex': _video,
};

// Tried on a Jellyfin 12.4 server, where that is what the reason says.
const _deprecated = 'deprecated';
const _inThePath = 'deprecated: the path carries it';
const _ignored = 'the server ignores it (12.4)';
const _noArtists = 'these items have no artists';
const _nowhere = 'the server shows it nowhere (12.4)';
const _queueOnStop = 'the server takes the queue from Stopped alone (12.4)';
const _overwritten = 'the server overwrites it with its own value';
const _progressive = 'for progressive streams alone';
const _params = 'the settings of the other parameters in one string';
const _streamOptions =
    'no effect (12.4): a codec option such as h264-level goes in params';
const _hls = 'a progressive stream has no segments';
const _video = 'the server does not read it for a sound file';

void main() {
  test('everything in the pinned spec can be sent, or says why not', () async {
    final operations = loadSpecOperations();
    final calls = await callEverySubApi();
    final gaps = specGaps(
      operations,
      sentTo(calls),
      freeFormKey: freeFormKey,
      resolve: resolveSpecRef,
    );
    final (:open, :stale) = explainGaps(gaps, _leftOut);
    final parameters = operations.values.expand((o) => o.parameters).length;
    // ignore: avoid_print
    print(
      'spec coverage: ${operations.length} operations and $parameters query '
      'parameters; ${gaps.length} gaps, ${open.length} without a reason',
    );
    expect(operations.length, greaterThan(340));
    expect(open, isEmpty, reason: 'never sent:\n${open.join('\n')}');
    expect(stale, isEmpty, reason: 'sent now, or no longer in the spec');
  });
}
