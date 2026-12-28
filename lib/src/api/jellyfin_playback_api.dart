// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_vocabulary.dart';

/// `/Sessions/Playing/*` — playback reporting.
///
/// Jellyfin uses 100-nanosecond "ticks" everywhere. 1 ms = 10_000 ticks,
/// 1 s = 10_000_000 ticks. Helpers below convert from [Duration].
///
/// {@category Playback negotiation and reporting}
class JellyfinPlaybackApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinPlaybackApi(this._http);

  /// Report playback start (`POST /Sessions/Playing`).
  ///
  /// Send it once for each track that starts. Jellyfin 12.4 counts the play
  /// of a song here, so a second one after a pause counts it twice.
  ///
  /// [method] is how the client plays the item (default
  /// [JellyfinPlayMethod.directPlay]).
  ///
  /// [position] is where playback starts: give it when you resume, so other
  /// clients do not show 0:00 until the first [progress]. It and the rest
  /// of the player's state mean the same as in [progress], and are left out
  /// when `null`.
  ///
  /// [audioStreamIndex] and [subtitleStreamIndex] are the tracks chosen
  /// (`-1` for no subtitles), [liveStreamId] the open live stream, and
  /// [playlistItemId] the entry of your queue, which tells two plays of one
  /// item apart. Other clients read them on the session.
  ///
  /// [item] shows something the library does not have, such as a radio, as a
  /// `BaseItemDto`: `{'Name': 'My radio', 'Type': 'Audio'}`.
  Future<void> start({
    required String itemId,
    String? playSessionId,
    String? mediaSourceId,
    JellyfinPlayMethod? method,
    bool canSeek = true,
    Duration? position,
    bool? isPaused,
    int? volumeLevel,
    bool? isMuted,
    JellyfinPlaybackOrder? order,
    JellyfinRepeatMode? repeat,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
    String? liveStreamId,
    String? playlistItemId,
    Map<String, Object?>? item,
  }) async {
    await _http.request<void>(
      '/Sessions/Playing',
      method: 'POST',
      data: {
        'ItemId': itemId,
        if (position != null) 'PositionTicks': _ticks(position),
        'IsPaused': ?isPaused,
        'IsMuted': ?isMuted,
        'VolumeLevel': ?volumeLevel,
        'PlaySessionId': ?playSessionId,
        'MediaSourceId': ?mediaSourceId,
        'PlayMethod': (method ?? JellyfinPlayMethod.directPlay).wire,
        'CanSeek': canSeek,
        if (order != null) 'PlaybackOrder': order.wire,
        if (repeat != null) 'RepeatMode': repeat.wire,
        'AudioStreamIndex': ?audioStreamIndex,
        'SubtitleStreamIndex': ?subtitleStreamIndex,
        'LiveStreamId': ?liveStreamId,
        'PlaylistItemId': ?playlistItemId,
        'Item': ?item,
      },
    );
  }

  /// Report playback progress (`POST /Sessions/Playing/Progress`) — the
  /// heartbeat, recommended every 10 s, and on pause and resume.
  ///
  /// [method] defaults to [JellyfinPlayMethod.directPlay]; [order] and
  /// [repeat] are left out when `null`.
  ///
  /// Each report replaces the state on the server, so send [canSeek],
  /// [audioStreamIndex], [subtitleStreamIndex] and the others of [start]
  /// again every time: what a report leaves out, the session loses.
  Future<void> progress({
    required String itemId,
    required Duration position,
    required bool isPaused,
    int? volumeLevel,
    bool isMuted = false,
    String? playSessionId,
    String? mediaSourceId,
    JellyfinPlayMethod? method,
    JellyfinPlaybackOrder? order,
    JellyfinRepeatMode? repeat,
    bool canSeek = true,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
    String? liveStreamId,
    String? playlistItemId,
    Map<String, Object?>? item,
  }) async {
    await _http.request<void>(
      '/Sessions/Playing/Progress',
      method: 'POST',
      data: {
        'ItemId': itemId,
        'PositionTicks': _ticks(position),
        'IsPaused': isPaused,
        'IsMuted': isMuted,
        'VolumeLevel': ?volumeLevel,
        'PlaySessionId': ?playSessionId,
        'MediaSourceId': ?mediaSourceId,
        'CanSeek': canSeek,
        'PlayMethod': (method ?? JellyfinPlayMethod.directPlay).wire,
        if (order != null) 'PlaybackOrder': order.wire,
        if (repeat != null) 'RepeatMode': repeat.wire,
        'AudioStreamIndex': ?audioStreamIndex,
        'SubtitleStreamIndex': ?subtitleStreamIndex,
        'LiveStreamId': ?liveStreamId,
        'PlaylistItemId': ?playlistItemId,
        'Item': ?item,
      },
    );
  }

  /// Report playback stopped.
  ///
  /// Send it for every track, after the last [progress] has been answered: a
  /// [progress] that arrives later makes the server believe that the track
  /// plays again. [position] is where the user stopped, so the whole length
  /// for a track played to its end.
  ///
  /// [failed] `true` says that playback broke: the server then keeps the
  /// resume position it had. [nowPlayingQueue] is what the player holds
  /// next; it stays on the session for other clients to read. Jellyfin 12.4
  /// takes the queue from this report alone.
  Future<void> stopped({
    required String itemId,
    required Duration position,
    String? playSessionId,
    String? mediaSourceId,
    String? liveStreamId,
    String? playlistItemId,
    bool failed = false,
    List<JellyfinQueueItem> nowPlayingQueue = const [],
    Map<String, Object?>? item,
  }) async {
    await _http.request<void>(
      '/Sessions/Playing/Stopped',
      method: 'POST',
      data: {
        'ItemId': itemId,
        'PositionTicks': _ticks(position),
        'PlaySessionId': ?playSessionId,
        'MediaSourceId': ?mediaSourceId,
        'LiveStreamId': ?liveStreamId,
        'PlaylistItemId': ?playlistItemId,
        if (failed) 'Failed': true,
        if (nowPlayingQueue.isNotEmpty)
          'NowPlayingQueue': [
            for (final entry in nowPlayingQueue)
              {'Id': entry.itemId, 'PlaylistItemId': ?entry.playlistItemId},
          ],
        'Item': ?item,
      },
    );
  }

  /// `POST /Sessions/Playing/Ping` — tell the server the transcode of
  /// [playSessionId] is still wanted.
  ///
  /// When it matters, measured on Jellyfin 12.0 with an HLS audio
  /// transcode (`hls.audioVariantUrl`), not re-measured on 12.2:
  ///
  /// * The job is filed under the `DeviceId` of the stream URL. The
  ///   library's URL builders use the auth header's device id, so the job
  ///   shows on this client's session (`/Sessions` → `TranscodingInfo`)
  ///   and ping, [progress] and [stopped] reach it. A URL carrying another
  ///   device id (a constant) leaves the job attached to no session.
  /// * A paused session that sent one [progress] with `isPaused: true` and
  ///   then nothing kept its job for the 130 s observed, without ping, and
  ///   resumed at once.
  /// * With a ping every 10 s the job also stayed up (100 s observed);
  ///   [stopped] ends it.
  ///
  /// So a player that keeps sending [progress] every ~10 s, as
  /// recommended, needs no ping. Ping covers the stretches with nothing to
  /// report — a long pause longer than you want to trust, buffering before
  /// the first `start` — at the cost of one tiny request.
  Future<void> ping({required String playSessionId}) async {
    await _http.request<void>(
      '/Sessions/Playing/Ping',
      method: 'POST',
      queryParameters: {'playSessionId': playSessionId},
    );
  }

  static int _ticks(Duration d) => d.inMilliseconds * 10000;
}
