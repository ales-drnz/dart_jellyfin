// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
/// @docImport 'jellyfin_audio_api.dart';
/// @docImport 'jellyfin_videos_api.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_json.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import 'jellyfin_url_helpers.dart';

/// `/Items/{itemId}/PlaybackInfo` and `/LiveStreams/Open|Close`.
///
/// Real device-profile negotiation. The server inspects the supplied
/// [JellyfinDeviceProfile] (codecs the client can decode, max bitrate,
/// supported containers, …) and returns one [JellyfinPlaybackInfo]
/// whose `mediaSources` already carries `supportsDirectPlay`,
/// `supportsDirectStream`, `supportsTranscoding` and the
/// `transcodingUrl` to use.
///
/// **Use this before [JellyfinVideosApi.streamUrl] or
/// [JellyfinAudioApi.universalStreamUrl] for any video session** — the
/// universal endpoints work for audio because the server's defaults are
/// good enough for music, but video transcoding decisions depend on
/// codec compatibility that only the device profile knows.
///
/// {@category Playback negotiation and reporting}
class JellyfinMediaInfoApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinMediaInfoApi(this._http);

  /// GET `/Items/{itemId}/PlaybackInfo`. Lightweight — server uses
  /// generic defaults instead of a device profile.
  ///
  /// The GET operation accepts only `itemId` and `userId`; it cannot honor
  /// bitrate/stream pinning or live-stream auto-open. Use [postedInfo] (the
  /// POST variant) when you need to pin a bitrate, audio/subtitle stream, or
  /// auto-open a live stream.
  Future<JellyfinPlaybackInfo> info({
    required String itemId,
    String? userId,
  }) async {
    return _http.requestJson(
      '/Items/${seg(itemId)}/PlaybackInfo',
      objectOrEmptyOf(JellyfinPlaybackInfo.fromJson),
      queryParameters: {'userId': ?(userId ?? _http.userId)},
    );
  }

  /// POST `/Items/{itemId}/PlaybackInfo`. **Use this for video** — the
  /// JSON body carries the full [JellyfinDeviceProfile] describing what
  /// the client can decode, so the server returns realistic direct-play
  /// decisions.
  ///
  /// The minimal body is `{ "UserId": "…", "DeviceProfile": { … } }`;
  /// all the other fields are optional pinning knobs (see [info]).
  /// [alwaysBurnInSubtitleWhenTranscoding] `true` draws the chosen subtitles
  /// on the picture whenever it is converted.
  Future<JellyfinPlaybackInfo> postedInfo({
    required String itemId,
    required JellyfinDeviceProfile deviceProfile,
    String? userId,
    int? maxStreamingBitrate,
    int? startTimeTicks,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
    int? maxAudioChannels,
    String? mediaSourceId,
    String? liveStreamId,
    bool autoOpenLiveStream = false,
    bool enableDirectPlay = true,
    bool enableDirectStream = true,
    bool enableTranscoding = true,
    bool allowVideoStreamCopy = true,
    bool allowAudioStreamCopy = true,
    bool? alwaysBurnInSubtitleWhenTranscoding,
  }) async {
    final body = <String, Object?>{
      'UserId': ?(userId ?? _http.userId),
      'DeviceProfile': deviceProfile.toJson(),
      'AutoOpenLiveStream': autoOpenLiveStream,
      'EnableDirectPlay': enableDirectPlay,
      'EnableDirectStream': enableDirectStream,
      'EnableTranscoding': enableTranscoding,
      'AllowVideoStreamCopy': allowVideoStreamCopy,
      'AllowAudioStreamCopy': allowAudioStreamCopy,
      'MaxStreamingBitrate': ?maxStreamingBitrate,
      'StartTimeTicks': ?startTimeTicks,
      'AudioStreamIndex': ?audioStreamIndex,
      'SubtitleStreamIndex': ?subtitleStreamIndex,
      'MaxAudioChannels': ?maxAudioChannels,
      'MediaSourceId': ?mediaSourceId,
      'LiveStreamId': ?liveStreamId,
      'AlwaysBurnInSubtitleWhenTranscoding':
          ?alwaysBurnInSubtitleWhenTranscoding,
    };
    return _http.requestJson(
      '/Items/${seg(itemId)}/PlaybackInfo',
      objectOrEmptyOf(JellyfinPlaybackInfo.fromJson),
      method: 'POST',
      data: body,
    );
  }

  /// Open a live stream once `postedInfo()` returned a
  /// [JellyfinPlaybackInfo] whose `mediaSources[0].requiresOpening` is
  /// true. The answer has one source, the opened one: its `id` is the
  /// `mediaSourceId` for [JellyfinVideosApi.streamUrl], and its
  /// `liveStreamId` closes it ([closeLiveStream]). [playSessionId] comes
  /// back as it was given.
  ///
  /// [directPlayProtocols] are the protocols your player opens itself
  /// (`Http`, `Rtsp`, …); without it the server takes `Http` alone.
  Future<JellyfinPlaybackInfo> openLiveStream({
    required String openToken,
    String? userId,
    String? playSessionId,
    int? maxStreamingBitrate,
    int? startTimeTicks,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
    int? maxAudioChannels,
    String? itemId,
    JellyfinDeviceProfile? deviceProfile,
    bool enableDirectPlay = true,
    bool enableDirectStream = true,
    List<String> directPlayProtocols = const [],
    bool? alwaysBurnInSubtitleWhenTranscoding,
  }) async {
    final body = <String, Object?>{
      'OpenToken': openToken,
      'UserId': ?(userId ?? _http.userId),
      'PlaySessionId': ?playSessionId,
      'MaxStreamingBitrate': ?maxStreamingBitrate,
      'StartTimeTicks': ?startTimeTicks,
      'AudioStreamIndex': ?audioStreamIndex,
      'SubtitleStreamIndex': ?subtitleStreamIndex,
      'MaxAudioChannels': ?maxAudioChannels,
      'ItemId': ?itemId,
      if (deviceProfile != null) 'DeviceProfile': deviceProfile.toJson(),
      if (!enableDirectPlay) 'EnableDirectPlay': false,
      if (!enableDirectStream) 'EnableDirectStream': false,
      if (directPlayProtocols.isNotEmpty)
        'DirectPlayProtocols': directPlayProtocols,
      'AlwaysBurnInSubtitleWhenTranscoding':
          ?alwaysBurnInSubtitleWhenTranscoding,
    };
    return _http.requestJson(
      '/LiveStreams/Open',
      // A `LiveStreamResponse`: one `MediaSource`, not a list.
      objectOrEmptyOf(
        (json) => JellyfinPlaybackInfo(
          mediaSources: asObjectList([
            ?json['MediaSource'],
          ], JellyfinMediaSource.fromJson),
          playSessionId: playSessionId,
          raw: kept(json),
        ),
      ),
      method: 'POST',
      data: body,
    );
  }

  /// Tear down a live stream previously opened via [openLiveStream].
  Future<void> closeLiveStream({required String liveStreamId}) async {
    await _http.request<void>(
      '/LiveStreams/Close',
      method: 'POST',
      queryParameters: {'liveStreamId': liveStreamId},
    );
  }

  /// Tiny endpoint that streams zeros — useful for measuring throughput
  /// when picking a streaming bitrate. The server returns `[size]` bytes
  /// filled with `0`; [size] is caller-controlled and defaults to ~100 KB
  /// (102400 bytes, the spec default), up to a spec maximum of 100000000.
  Future<int?> bitrateTestBytesLength({int size = 102400}) async {
    final res = await _http.requestBytes(
      '/Playback/BitrateTest',
      queryParameters: {'size': size},
      absoluteUrl: false,
    );
    return res.data?.length;
  }
}
