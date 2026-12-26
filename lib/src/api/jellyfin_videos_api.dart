// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
/// @docImport 'jellyfin_audio_api.dart';
/// @docImport 'jellyfin_media_info_api.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import 'jellyfin_url_helpers.dart';

/// Video streaming, additional parts, alternate sources.
///
/// Mirrors the `Videos` OpenAPI tag. As with [JellyfinAudioApi], the
/// URL builders here don't fetch the stream themselves — they assemble
/// a fully signed URL you hand to your video engine (mpv, AVPlayer,
/// ExoPlayer, …).
///
/// For real device-profile negotiation (direct-play vs transcoding
/// decisions, exact container/codec the server will produce) call
/// [JellyfinMediaInfoApi.postedInfo] first; the response carries a
/// `transcodingUrl` you can use verbatim instead of building one here.
///
/// {@category Video and subtitles}
class JellyfinVideosApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinVideosApi(this._http);

  /// `GET /Videos/{itemId}/stream(.{container})` — direct (or progressive
  /// transcoded) video stream.
  ///
  /// Returns `(url, ext)` where `ext` mirrors [container] for filename
  /// generation. Set [isStatic] = true to force the server to direct-stream
  /// the original file with no muxing; pass [params] (received from
  /// `PlaybackInfoResponse.mediaSources[0].transcodingUrl` query string)
  /// to replay a server-decided transcode.
  (String url, String extension) streamUrl({
    required String itemId,
    String? container,
    String? mediaSourceId,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
    String? subtitleMethod,
    int? maxAudioChannels,
    String? videoCodec,
    String? audioCodec,
    int? videoBitRate,
    int? audioBitRate,
    int? width,
    int? height,
    int? maxWidth,
    int? maxHeight,
    int? startTimeTicks,
    bool isStatic = false,
    String? playSessionId,
    String? tag,
    Map<String, String> params = const {},
  }) {
    final base = _http.requireBaseUrl();
    final ext = container ?? '';
    final path = ext.isEmpty
        ? '/Videos/${seg(itemId)}/stream'
        : '/Videos/${seg(itemId)}/stream.$ext';
    final qp = <String, String>{
      'ApiKey': _http.requireToken(),
      'DeviceId': _http.credentials.deviceId,
      if (isStatic) 'Static': 'true',
      'MediaSourceId': ?mediaSourceId,
      if (audioStreamIndex != null) 'AudioStreamIndex': '$audioStreamIndex',
      if (subtitleStreamIndex != null)
        'SubtitleStreamIndex': '$subtitleStreamIndex',
      'SubtitleMethod': ?subtitleMethod,
      if (maxAudioChannels != null) 'MaxAudioChannels': '$maxAudioChannels',
      'VideoCodec': ?videoCodec,
      'AudioCodec': ?audioCodec,
      if (videoBitRate != null) 'VideoBitRate': '$videoBitRate',
      if (audioBitRate != null) 'AudioBitRate': '$audioBitRate',
      if (width != null) 'Width': '$width',
      if (height != null) 'Height': '$height',
      if (maxWidth != null) 'MaxWidth': '$maxWidth',
      if (maxHeight != null) 'MaxHeight': '$maxHeight',
      if (startTimeTicks != null) 'StartTimeTicks': '$startTimeTicks',
      'PlaySessionId': ?playSessionId,
      'Tag': ?tag,
      ...params,
    };
    return ('$base$path?${encodeQuery(qp)}', ext);
  }

  /// "Additional parts" — multi-file movies (CD1/CD2, parts/halves).
  Future<JellyfinQueryResult<JellyfinItem>> additionalParts({
    required String itemId,
  }) async => _http.requestJson(
    '/Videos/${seg(itemId)}/AdditionalParts',
    queryParameters: {'userId': ?_http.userId},
    queryResultOf(JellyfinItem.fromJson),
  );

  /// `DELETE /Videos/{itemId}/AlternateSources` — remove the
  /// alternate-source versions linked to this video. Keeps the
  /// primary file; only the links to the alternates are dropped.
  /// Admin / library editor.
  Future<void> deleteAlternateSources({required String itemId}) async {
    await _http.request<void>(
      '/Videos/${seg(itemId)}/AlternateSources',
      method: 'DELETE',
    );
  }

  /// `GET /Videos/{videoId}/{mediaSourceId}/Attachments/{index}` —
  /// URL to a font / image / SDH track embedded in the video (used
  /// e.g. by libass for fonts inside MKV).
  String attachmentUrl({
    required String videoId,
    required String mediaSourceId,
    required int index,
  }) {
    return '${_http.requireBaseUrl()}/Videos/${seg(videoId)}/${seg(mediaSourceId)}'
        '/Attachments/$index${_http.apiKeyQuery}';
  }

  /// `POST /Videos/MergeVersions?ids={ids}` — merge several videos
  /// into one "Versions" group so the player can present them as
  /// alternate sources of the same title. Admin / library editor.
  Future<void> mergeVersions({required List<String> ids}) async {
    await _http.request<void>(
      '/Videos/MergeVersions',
      method: 'POST',
      queryParameters: {'ids': ids},
    );
  }
}
