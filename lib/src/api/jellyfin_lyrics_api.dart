// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
/// @docImport 'jellyfin_audio_api.dart';
library;

import 'dart:typed_data';

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import 'jellyfin_query_helpers.dart';
import 'jellyfin_url_helpers.dart';

/// `/Audio/.../Lyrics` and `/Providers/Lyrics/{id}` — lyric upload,
/// removal, and remote (provider) search/download.
///
/// Wraps the write and remote operations of the `Lyrics` OpenAPI tag.
/// The read, `GET /Audio/{id}/Lyrics`, is [JellyfinAudioApi.lyrics].
///
/// {@category Search and lyrics}
class JellyfinLyricsApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinLyricsApi(this._http);

  /// `POST /Audio/{itemId}/Lyrics?fileName={name}` — upload a lyric
  /// file body (e.g. `.lrc`) and attach it to the track.
  ///
  /// [body] is the raw file bytes. The server picks the parser from
  /// [fileName]'s extension.
  ///
  /// The answer is the lyric as the server parsed it — cues included for
  /// an enhanced LRC. Prefer it to an immediate
  /// [JellyfinAudioApi.lyrics]: on Jellyfin 12.0 that was seen to answer
  /// "no lyrics" for a moment while the server re-attached the new file.
  Future<JellyfinLyrics?> upload({
    required String itemId,
    required String fileName,
    required Uint8List body,
  }) async {
    final res = await _http.request<Map<String, Object?>>(
      '/Audio/${seg(itemId)}/Lyrics',
      method: 'POST',
      queryParameters: {'fileName': fileName},
      data: body,
      extraHeaders: const {'Content-Type': 'application/octet-stream'},
    );
    final data = res.data;
    if (data == null) return null;
    return JellyfinLyrics.fromJson(data);
  }

  /// `DELETE /Audio/{itemId}/Lyrics` — remove the lyrics currently
  /// attached to the track.
  Future<void> delete({required String itemId}) async {
    await _http.request<void>('/Audio/${seg(itemId)}/Lyrics', method: 'DELETE');
  }

  /// `GET /Audio/{itemId}/RemoteSearch/Lyrics` — search the
  /// configured lyric provider plugins for matches against this
  /// track. Each result map carries an `Id` to feed into
  /// [downloadRemote].
  Future<List<JellyfinRemoteLyric>> searchRemote({
    required String itemId,
  }) async => _http.requestJson(
    '/Audio/${seg(itemId)}/RemoteSearch/Lyrics',
    listOf(JellyfinRemoteLyric.fromJson),
  );

  /// `POST /Audio/{itemId}/RemoteSearch/Lyrics/{lyricId}` — download
  /// a remote lyric result (id from [searchRemote]) and attach it to
  /// the track.
  Future<JellyfinLyrics?> downloadRemote({
    required String itemId,
    required String lyricId,
  }) async {
    final res = await _http.request<Map<String, Object?>>(
      '/Audio/${seg(itemId)}/RemoteSearch/Lyrics/${seg(lyricId)}',
      method: 'POST',
    );
    final data = res.data;
    if (data == null) return null;
    return JellyfinLyrics.fromJson(data);
  }

  /// `GET /Providers/Lyrics/{lyricId}` — preview a remote lyric
  /// result without attaching it. Same id as [downloadRemote]. `null`
  /// when the providers have no such lyric (a `404`).
  Future<JellyfinLyrics?> previewRemote({required String lyricId}) async =>
      _http.requestJsonOrNull(
        '/Providers/Lyrics/${seg(lyricId)}',
        objectOf(JellyfinLyrics.fromJson),
      );
}
