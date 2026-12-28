// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import '../jellyfin_transcode_options.dart';
import 'jellyfin_query_helpers.dart';
import 'jellyfin_url_helpers.dart';

/// Audio streaming, lyrics, instant mix.
///
/// These methods primarily BUILD URLs — they don't fetch the audio
/// stream itself. Hand the URL to your audio engine (mpv, AVPlayer, …).
///
/// {@category Audio streaming and HLS}
class JellyfinAudioApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinAudioApi(this._http);

  static const _aacInM4a = 'm4a|aac';
  static const _containers = [
    'mp3',
    'aac',
    _aacInM4a,
    'flac',
    'ogg',
    'opus',
    'wav',
  ];

  /// `GET /Audio/{itemId}/universal` — the recommended streaming
  /// endpoint. The server decides whether to direct-play or transcode
  /// based on the supplied parameters.
  ///
  /// [containers] are the files your player opens as they are; the server
  /// converts any other. `m4a|aac` is an `.m4a` with AAC inside: many
  /// players cannot read the ALAC that others hold, so that one is
  /// converted. Pass `m4a` when yours can.
  ///
  /// With [maxAudioChannels], [maxAudioSampleRate] or [maxAudioBitDepth] the
  /// default list has no `m4a|aac`: the server (12.4) does not hold a
  /// container that names its codec to these limits. A list of yours is sent
  /// as it is.
  ///
  /// [startTimeTicks] is where a conversion starts, and is sent only with a
  /// [transcodingProtocol] of `http`. An HLS playlist covers the whole
  /// track, so seek in the player: with a start time the server (12.4)
  /// refuses every segment.
  ///
  /// Returns a fully signed URL with `ApiKey` set so `<audio>` /
  /// `Uri.parse` users don't need extra headers.
  String universalStreamUrl({
    required String itemId,
    List<String> containers = _containers,
    String? mediaSourceId,
    int? maxStreamingBitrate,
    int? audioBitRate,
    String? audioCodec,
    int? maxAudioChannels,
    int? transcodingAudioChannels,
    int? maxAudioSampleRate,
    int? maxAudioBitDepth,
    String transcodingContainer = 'ts',
    String transcodingProtocol = 'hls',
    int? startTimeTicks,
    String? playSessionId,
    bool enableAudioVbrEncoding = true,
    bool enableRedirection = true,
    bool enableRemoteMedia = false,
    bool breakOnNonKeyFrames = false,
  }) {
    final limited =
        maxAudioChannels != null ||
        maxAudioSampleRate != null ||
        maxAudioBitDepth != null;
    return _http.signedUrl('/Audio/$itemId/universal', {
      'UserId': _http.userId,
      'DeviceId': _http.credentials.deviceId,
      'Container':
          (limited && identical(containers, _containers)
                  ? containers.where((c) => c != _aacInM4a)
                  : containers)
              .join(','),
      'TranscodingContainer': transcodingContainer,
      'TranscodingProtocol': transcodingProtocol,
      'EnableAudioVbrEncoding': enableAudioVbrEncoding,
      'EnableRedirection': enableRedirection,
      'EnableRemoteMedia': enableRemoteMedia,
      'BreakOnNonKeyFrames': breakOnNonKeyFrames,
      'MediaSourceId': ?mediaSourceId,
      'MaxStreamingBitrate': ?maxStreamingBitrate,
      'AudioBitRate': ?audioBitRate,
      'AudioCodec': ?audioCodec,
      'MaxAudioChannels': ?maxAudioChannels,
      'TranscodingAudioChannels': ?transcodingAudioChannels,
      'MaxAudioSampleRate': ?maxAudioSampleRate,
      'MaxAudioBitDepth': ?maxAudioBitDepth,
      if (transcodingProtocol.toLowerCase() != 'hls')
        'StartTimeTicks': ?startTimeTicks,
      'PlaySessionId': ?playSessionId,
    });
  }

  /// Direct (non-transcoded) audio stream URL — `/Audio/{id}/stream`.
  /// Best quality + smallest CPU on the server, but the client must be
  /// able to decode whatever the file contains.
  ///
  /// Returns `(url, ext)` where `ext` mirrors [container] for downstream
  /// filename generation.
  ///
  /// [playSessionId] names the play session, as in the other builders.
  /// [mediaSourceId] picks one of the item's files, when it has several.
  (String url, String extension) directStreamUrl({
    required String itemId,
    String? container,
    bool isStatic = true,
    String? playSessionId,
    String? mediaSourceId,
  }) {
    final ext = container ?? '';
    final path = ext.isEmpty
        ? '/Audio/$itemId/stream'
        : '/Audio/$itemId/stream.$ext';
    return (
      _http.signedUrl(path, {
        'DeviceId': _http.credentials.deviceId,
        if (isStatic) 'Static': 'true',
        'PlaySessionId': ?playSessionId,
        'MediaSourceId': ?mediaSourceId,
      }),
      ext,
    );
  }

  /// A progressive transcode — one file, not HLS segments — at
  /// `/Audio/{id}/stream.{container}`: what a download of a smaller copy
  /// wants (a seekable file with a known extension).
  ///
  /// Measured on Jellyfin 12.2:
  ///
  /// * [audioBitRate] (bits per second) sets the bitrate: 32000 gave a
  ///   32 kbps AAC, 256000 a 256 kbps one. `maxStreamingBitrate` is not
  ///   read by this route (it is the HLS routes' cap), so there is no such
  ///   parameter here.
  /// * [container] must hold [audioCodec]: `mp3` in `m4a` answers 500.
  /// * The server reuses a running transcode of the same item for the
  ///   same device and play session, whatever the other parameters say:
  ///   give each download its own [playSessionId].
  ///
  /// [startTimeTicks] is where in the track the copy starts. [options] has
  /// the settings that are seldom needed.
  ///
  /// Returns `(url, container)`.
  (String url, String extension) transcodedStreamUrl({
    required String itemId,
    required String audioCodec,
    required String container,
    required String playSessionId,
    int? audioBitRate,
    int? audioChannels,
    int? maxAudioChannels,
    int? audioSampleRate,
    String? mediaSourceId,
    int? startTimeTicks,
    JellyfinTranscodeOptions options = const JellyfinTranscodeOptions(),
  }) => (
    _http.signedUrl('/Audio/$itemId/stream.$container', {
      'DeviceId': _http.credentials.deviceId,
      'Static': 'false',
      ...options.audioProgressive,
      'PlaySessionId': playSessionId,
      'AudioCodec': audioCodec,
      'AudioBitRate': ?audioBitRate,
      'AudioChannels': ?audioChannels,
      'MaxAudioChannels': ?maxAudioChannels,
      'AudioSampleRate': ?audioSampleRate,
      'MediaSourceId': ?mediaSourceId,
      'StartTimeTicks': ?startTimeTicks,
    }),
    container,
  );

  /// Lyrics for a track, parsed into [JellyfinLyrics].
  ///
  /// Returns `null` when:
  ///   - [itemId] is empty,
  ///   - the server returns 404, or
  ///   - the response body is empty.
  ///
  /// Jellyfin answers 404 both for a track without lyrics and for an id
  /// that names no item (12.2), so `null` does not tell the two apart.
  /// Other errors (a malformed id is a 400) are thrown.
  Future<JellyfinLyrics?> lyrics({required String itemId}) async {
    if (itemId.isEmpty) return null;
    return _http.requestJsonOrNull(
      '/Audio/${seg(itemId)}/Lyrics',
      objectOf(JellyfinLyrics.fromJson),
    );
  }
}
