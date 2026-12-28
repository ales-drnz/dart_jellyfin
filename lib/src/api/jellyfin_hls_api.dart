// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
/// @docImport '../jellyfin_credentials.dart';
/// @docImport 'jellyfin_audio_api.dart';
/// @docImport 'jellyfin_media_info_api.dart';
/// @docImport 'jellyfin_playback_api.dart';
/// @docImport 'jellyfin_videos_api.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_transcode_options.dart';
import 'jellyfin_url_helpers.dart';

/// HLS master / variant / segment URLs for both audio and video.
///
/// Wraps the `DynamicHls` and `HlsSegment` OpenAPI tags. As with
/// [JellyfinAudioApi] and [JellyfinVideosApi], these methods build
/// signed URLs — they don't fetch segments themselves.
///
/// A playlist always covers the whole item. To start further on, seek in
/// the player: Jellyfin 12.4 answers 400 to every segment of a playlist
/// that was asked for with a start time.
///
/// {@category Audio streaming and HLS}
class JellyfinHlsApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinHlsApi(this._http);

  // ─── Audio ────────────────────────────────────────────────────────

  /// `GET /Audio/{itemId}/master.m3u8` — adaptive HLS master playlist
  /// for audio. The server can list multiple variants if bandwidth
  /// adaptation is enabled. Parameters as for [audioVariantUrl].
  ///
  /// This route needs a source: without [mediaSourceId] it is [itemId], the
  /// id of an item's own file.
  String audioMasterUrl({
    required String itemId,
    String? mediaSourceId,
    int? maxStreamingBitrate,
    int? audioBitRate,
    String? audioCodec,
    int? audioChannels,
    int? maxAudioChannels,
    int? audioSampleRate,
    int? maxAudioBitDepth,
    @Deprecated(
      'Not sent: Jellyfin refuses every segment with it. Seek in the player.',
    )
    int? startTimeTicks,
    String? playSessionId,
    String? tag,
    String? segmentContainer,
    int? segmentLength,
    int? minSegments,
    bool? enableAutoStreamCopy,
    bool? allowAudioStreamCopy,
    bool breakOnNonKeyFrames = false,
    String? context,
    JellyfinTranscodeOptions options = const JellyfinTranscodeOptions(),
    Map<String, String> params = const {},
  }) => _http.signedUrl('/Audio/$itemId/master.m3u8', {
    'DeviceId': _http.credentials.deviceId,
    ...options.audioHls,
    'MediaSourceId': mediaSourceId ?? itemId,
    'MaxStreamingBitrate': ?maxStreamingBitrate,
    'AudioBitRate': ?audioBitRate,
    'AudioCodec': ?audioCodec,
    'AudioChannels': ?audioChannels,
    'MaxAudioChannels': ?maxAudioChannels,
    'AudioSampleRate': ?audioSampleRate,
    'MaxAudioBitDepth': ?maxAudioBitDepth,
    'PlaySessionId': ?playSessionId,
    'Tag': ?tag,
    'SegmentContainer': ?segmentContainer,
    'SegmentLength': ?segmentLength,
    'MinSegments': ?minSegments,
    'EnableAutoStreamCopy': ?enableAutoStreamCopy,
    'AllowAudioStreamCopy': ?allowAudioStreamCopy,
    if (breakOnNonKeyFrames) 'BreakOnNonKeyFrames': 'true',
    'Context': ?context,
    ...params,
  });

  /// `GET /Audio/{itemId}/main.m3u8` — a single-variant playlist (when
  /// you don't need adaptation; lighter and easier for some clients).
  ///
  /// The URL carries the token as `ApiKey` and, as `DeviceId`, the very
  /// id the auth header sends ([JellyfinCredentials.deviceId]) — never a
  /// constant: Jellyfin files the transcoding job under that device, and
  /// the session reports ([JellyfinPlaybackApi.progress], `stopped`,
  /// `ping`) find the job through it and [playSessionId].
  ///
  /// Pass a [playSessionId] (from [JellyfinMediaInfoApi] or one you mint)
  /// so the same id can keep the job alive and stop it; see
  /// [JellyfinPlaybackApi.ping].
  ///
  /// [segmentContainer] is the segment format (`ts`, `mp4`); a parameter
  /// named `container` is not read by this route. [segmentLength] is in
  /// seconds; [minSegments] is how many segments the server makes before
  /// answering. [enableAutoStreamCopy] / [allowAudioStreamCopy] `false`
  /// force a real transcode to [audioCodec] at [audioBitRate]. [context]
  /// is the `EncodingContext` (`Streaming` or `Static`). [params] adds any
  /// other query parameter verbatim. [options] has the settings that are
  /// seldom needed.
  String audioVariantUrl({
    required String itemId,
    String? mediaSourceId,
    int? maxStreamingBitrate,
    int? audioBitRate,
    String? audioCodec,
    int? audioChannels,
    int? maxAudioChannels,
    int? audioSampleRate,
    int? maxAudioBitDepth,
    @Deprecated(
      'Not sent: Jellyfin refuses every segment with it. Seek in the player.',
    )
    int? startTimeTicks,
    String? playSessionId,
    String? tag,
    String? segmentContainer,
    int? segmentLength,
    int? minSegments,
    bool? enableAutoStreamCopy,
    bool? allowAudioStreamCopy,
    bool breakOnNonKeyFrames = false,
    String? context,
    JellyfinTranscodeOptions options = const JellyfinTranscodeOptions(),
    Map<String, String> params = const {},
  }) => _http.signedUrl('/Audio/$itemId/main.m3u8', {
    'DeviceId': _http.credentials.deviceId,
    ...options.audioHls,
    'MediaSourceId': ?mediaSourceId,
    'MaxStreamingBitrate': ?maxStreamingBitrate,
    'AudioBitRate': ?audioBitRate,
    'AudioCodec': ?audioCodec,
    'AudioChannels': ?audioChannels,
    'MaxAudioChannels': ?maxAudioChannels,
    'AudioSampleRate': ?audioSampleRate,
    'MaxAudioBitDepth': ?maxAudioBitDepth,
    'PlaySessionId': ?playSessionId,
    'Tag': ?tag,
    'SegmentContainer': ?segmentContainer,
    'SegmentLength': ?segmentLength,
    'MinSegments': ?minSegments,
    'EnableAutoStreamCopy': ?enableAutoStreamCopy,
    'AllowAudioStreamCopy': ?allowAudioStreamCopy,
    if (breakOnNonKeyFrames) 'BreakOnNonKeyFrames': 'true',
    'Context': ?context,
    ...params,
  });

  /// `GET /Audio/{itemId}/hls1/{playlistId}/{segmentId}.{container}` —
  /// individual HLS audio segment. The `playlistId` value is sent
  /// inside the variant playlist; you rarely need to build this URL
  /// manually because the player walks the `.m3u8`.
  String audioSegmentUrl({
    required String itemId,
    required String playlistId,
    required int segmentId,
    required String container,
    String? playSessionId,
  }) => _http.signedUrl(
    '/Audio/$itemId/hls1/$playlistId/$segmentId.$container',
    {'DeviceId': _http.credentials.deviceId, 'PlaySessionId': ?playSessionId},
  );

  // ─── Video ────────────────────────────────────────────────────────

  /// `GET /Videos/{itemId}/master.m3u8` — adaptive HLS master playlist
  /// for video.
  ///
  /// This route needs a source: without [mediaSourceId] it is [itemId], the
  /// id of an item's own file.
  ///
  /// [enableAdaptiveBitrateStreaming] lists the film at lower bitrates too,
  /// so the player can step down on a slow network. It needs [videoBitRate],
  /// a picture that is converted and a client outside the server's own
  /// network (12.4). [enableTrickplay] `false` leaves the preview images of
  /// the seek bar out of the playlist, which has them by default.
  ///
  /// [options] has the settings that are seldom needed.
  String videoMasterUrl({
    required String itemId,
    String? mediaSourceId,
    String? videoCodec,
    String? audioCodec,
    int? videoBitRate,
    int? audioBitRate,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
    String? subtitleMethod,
    int? maxAudioChannels,
    int? width,
    int? height,
    int? maxWidth,
    int? maxHeight,
    @Deprecated(
      'Not sent: Jellyfin refuses every segment with it. Seek in the player.',
    )
    int? startTimeTicks,
    String? playSessionId,
    String? tag,
    bool breakOnNonKeyFrames = false,
    bool? enableAdaptiveBitrateStreaming,
    bool? enableTrickplay,
    JellyfinTranscodeOptions options = const JellyfinTranscodeOptions(),
    Map<String, String> params = const {},
  }) => _http.signedUrl('/Videos/$itemId/master.m3u8', {
    'DeviceId': _http.credentials.deviceId,
    ...options.videoHls,
    'MediaSourceId': mediaSourceId ?? itemId,
    'VideoCodec': ?videoCodec,
    'AudioCodec': ?audioCodec,
    'VideoBitRate': ?videoBitRate,
    'AudioBitRate': ?audioBitRate,
    'AudioStreamIndex': ?audioStreamIndex,
    'SubtitleStreamIndex': ?subtitleStreamIndex,
    'SubtitleMethod': ?subtitleMethod,
    'MaxAudioChannels': ?maxAudioChannels,
    'Width': ?width,
    'Height': ?height,
    'MaxWidth': ?maxWidth,
    'MaxHeight': ?maxHeight,
    'PlaySessionId': ?playSessionId,
    'Tag': ?tag,
    'EnableAdaptiveBitrateStreaming': ?enableAdaptiveBitrateStreaming,
    'EnableTrickplay': ?enableTrickplay,
    if (breakOnNonKeyFrames) 'BreakOnNonKeyFrames': 'true',
    ...params,
  });

  /// `GET /Videos/{itemId}/main.m3u8` — single-variant playlist.
  /// Parameters as for [videoMasterUrl].
  String videoVariantUrl({
    required String itemId,
    String? mediaSourceId,
    String? videoCodec,
    String? audioCodec,
    int? videoBitRate,
    int? audioBitRate,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
    String? subtitleMethod,
    int? maxAudioChannels,
    int? width,
    int? height,
    int? maxWidth,
    int? maxHeight,
    @Deprecated(
      'Not sent: Jellyfin refuses every segment with it. Seek in the player.',
    )
    int? startTimeTicks,
    String? playSessionId,
    String? tag,
    JellyfinTranscodeOptions options = const JellyfinTranscodeOptions(),
    Map<String, String> params = const {},
  }) => _http.signedUrl('/Videos/$itemId/main.m3u8', {
    'DeviceId': _http.credentials.deviceId,
    ...options.videoHls,
    'MediaSourceId': ?mediaSourceId,
    'VideoCodec': ?videoCodec,
    'AudioCodec': ?audioCodec,
    'VideoBitRate': ?videoBitRate,
    'AudioBitRate': ?audioBitRate,
    'AudioStreamIndex': ?audioStreamIndex,
    'SubtitleStreamIndex': ?subtitleStreamIndex,
    'SubtitleMethod': ?subtitleMethod,
    'MaxAudioChannels': ?maxAudioChannels,
    'Width': ?width,
    'Height': ?height,
    'MaxWidth': ?maxWidth,
    'MaxHeight': ?maxHeight,
    'PlaySessionId': ?playSessionId,
    'Tag': ?tag,
    ...params,
  });

  /// `GET /Videos/{itemId}/hls1/{playlistId}/{segmentId}.{container}` —
  /// individual HLS video segment.
  String videoSegmentUrl({
    required String itemId,
    required String playlistId,
    required int segmentId,
    required String container,
    String? playSessionId,
  }) => _http.signedUrl(
    '/Videos/$itemId/hls1/$playlistId/$segmentId.$container',
    {'DeviceId': _http.credentials.deviceId, 'PlaySessionId': ?playSessionId},
  );

  /// `GET /Videos/{itemId}/live.m3u8` — live (continuously updating)
  /// HLS playlist. Used for live TV and Quick Sync HLS streams.
  String videoLiveUrl({
    required String itemId,
    String? mediaSourceId,
    String? videoCodec,
    String? audioCodec,
    String? container,
    int? maxAudioChannels,
    int? videoBitRate,
    int? audioBitRate,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
    String? subtitleMethod,
    int? width,
    int? height,
    int? maxWidth,
    int? maxHeight,
    String? playSessionId,
    JellyfinTranscodeOptions options = const JellyfinTranscodeOptions(),
    Map<String, String> params = const {},
  }) => _http.signedUrl('/Videos/$itemId/live.m3u8', {
    'DeviceId': _http.credentials.deviceId,
    ...options.videoLive,
    'MediaSourceId': ?mediaSourceId,
    'VideoCodec': ?videoCodec,
    'AudioCodec': ?audioCodec,
    'Container': ?container,
    'MaxAudioChannels': ?maxAudioChannels,
    'VideoBitRate': ?videoBitRate,
    'AudioBitRate': ?audioBitRate,
    'AudioStreamIndex': ?audioStreamIndex,
    'SubtitleStreamIndex': ?subtitleStreamIndex,
    'SubtitleMethod': ?subtitleMethod,
    'Width': ?width,
    'Height': ?height,
    'MaxWidth': ?maxWidth,
    'MaxHeight': ?maxHeight,
    'PlaySessionId': ?playSessionId,
    ...params,
  });

  // ─── Legacy HLS (HlsSegment tag) ─────────────────────────────────

  /// `GET /Audio/{itemId}/hls/{segmentId}/stream.aac` — legacy
  /// audio HLS segment in AAC. New clients should prefer
  /// [audioSegmentUrl] (`/hls1/...`).
  String audioLegacyAacSegmentUrl({
    required String itemId,
    required int segmentId,
  }) => _http.signedUrl('/Audio/$itemId/hls/$segmentId/stream.aac');

  /// `GET /Audio/{itemId}/hls/{segmentId}/stream.mp3` — legacy
  /// audio HLS segment in MP3.
  String audioLegacyMp3SegmentUrl({
    required String itemId,
    required int segmentId,
  }) => _http.signedUrl('/Audio/$itemId/hls/$segmentId/stream.mp3');

  /// `GET /Videos/{itemId}/hls/{playlistId}/{segmentId}.{segmentContainer}`
  /// — legacy video HLS segment. New clients should prefer
  /// [videoSegmentUrl] (`/hls1/...`).
  String videoLegacySegmentUrl({
    required String itemId,
    required String playlistId,
    required int segmentId,
    required String segmentContainer,
  }) => _http.signedUrl(
    '/Videos/$itemId/hls/$playlistId/$segmentId.$segmentContainer',
  );

  /// `GET /Videos/{itemId}/hls/{playlistId}/stream.m3u8` — legacy
  /// video HLS playlist.
  String videoLegacyPlaylistUrl({
    required String itemId,
    required String playlistId,
  }) => _http.signedUrl('/Videos/$itemId/hls/$playlistId/stream.m3u8');
}
