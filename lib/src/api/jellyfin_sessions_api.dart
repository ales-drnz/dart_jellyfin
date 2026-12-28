// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
/// @docImport 'jellyfin_playback_api.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import '../jellyfin_vocabulary.dart';
import 'jellyfin_url_helpers.dart';

/// `/Sessions/*` — list active sessions, send remote-control commands,
/// register your own client as a cast target.
///
/// Maps the `Session` OpenAPI tag (~16 operations). Together with the
/// per-session playstate ([JellyfinPlaybackApi]) this is the full
/// "cast / remote control" surface.
///
/// {@category Sessions and SyncPlay}
class JellyfinSessionsApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinSessionsApi(this._http);

  // ─── Listing ───────────────────────────────────────────────────────

  /// GET `/Sessions` — every active session the server can see.
  ///
  /// [controllableByUserId] limits the result to sessions the named
  /// user is allowed to control (useful when the caller is an admin).
  /// [activeWithinSeconds] keeps only recently-active sessions.
  Future<List<JellyfinSession>> list({
    String? controllableByUserId,
    int? activeWithinSeconds,
    String? deviceId,
  }) async {
    final qp = <String, Object?>{};
    if (controllableByUserId != null) {
      qp['controllableByUserId'] = controllableByUserId;
    }
    if (activeWithinSeconds != null) {
      qp['activeWithinSeconds'] = activeWithinSeconds;
    }
    if (deviceId != null) qp['deviceId'] = deviceId;
    return _http.requestJson(
      '/Sessions',
      queryParameters: qp,
      listOf(JellyfinSession.fromJson),
    );
  }

  // ─── Capabilities (register this client as a cast target) ──────────

  /// POST `/Sessions/Capabilities` — tells the server which playback
  /// surfaces this client can handle (Play, PlayState, Volume, …)
  /// and which media types it knows. Other clients will list this one
  /// as a cast target once capabilities are registered.
  ///
  /// [supportedCommands] values must come from the `GeneralCommandType`
  /// enum (see [JellyfinGeneralCommand]). Playstate actions such as
  /// pause/stop/seek are issued separately via
  /// [sendPlaystateCommand]; the `PlayState` capability advertises that
  /// this client accepts them.
  ///
  /// [sessionId] speaks for another session of the user, instead of this
  /// client's own.
  Future<void> postCapabilities({
    List<JellyfinMediaType> playableMediaTypes = const [
      JellyfinMediaType.audio,
    ],
    List<String> supportedCommands = const ['Play', 'PlayState'],
    bool supportsMediaControl = false,
    bool supportsPersistentIdentifier = true,
    String? sessionId,
  }) async {
    await _http.request<void>(
      '/Sessions/Capabilities',
      method: 'POST',
      queryParameters: {
        'playableMediaTypes': playableMediaTypes,
        'supportedCommands': supportedCommands,
        'supportsMediaControl': supportsMediaControl,
        'supportsPersistentIdentifier': supportsPersistentIdentifier,
        'id': ?sessionId,
      },
    );
  }

  /// POST `/Sessions/Capabilities/Full` — same as [postCapabilities]
  /// but accepts the full `ClientCapabilitiesDto` body for advanced
  /// declarations (device profile, app store url, icon url, …).
  Future<void> postFullCapabilities({
    required Map<String, Object?> body,
    String? sessionId,
  }) async {
    await _http.request<void>(
      '/Sessions/Capabilities/Full',
      method: 'POST',
      queryParameters: {'id': ?sessionId},
      data: body,
    );
  }

  /// POST `/Sessions/Logout` — tells the server the user logged out;
  /// the session is closed and any pending now-playing entries cleared.
  Future<void> reportSessionEnded() async {
    await _http.request<void>('/Sessions/Logout', method: 'POST');
  }

  /// POST `/Sessions/Viewing` — used to tell the server the user is
  /// browsing (NOT playing) a given item. Drives "now viewing"
  /// indicators on shared accounts. [sessionId] speaks for another session of
  /// the user, instead of this client's own.
  Future<void> reportViewing({
    required String itemId,
    String? sessionId,
  }) async {
    await _http.request<void>(
      '/Sessions/Viewing',
      method: 'POST',
      queryParameters: {'itemId': itemId, 'sessionId': ?sessionId},
    );
  }

  // ─── Remote control: instruct a session to play / control / display ─

  /// POST `/Sessions/{sessionId}/Playing` — instruct a remote session
  /// to start playing a list of items. The `playCommand` controls
  /// whether the target queues, replaces, or inserts. See
  /// [JellyfinPlayCommand] for the accepted values.
  ///
  /// [itemIds] travel in the URL, which holds about 200 of them: more gives
  /// a `414`. Send the first ones here and add the rest with
  /// [JellyfinPlayCommand.playLast].
  ///
  /// [audioStreamIndex] and [subtitleStreamIndex] ask for these tracks of the
  /// first item, `-1` for no subtitles.
  Future<void> play({
    required String sessionId,
    required List<String> itemIds,
    String playCommand =
        'PlayNow', // PlayNow | PlayNext | PlayLast | PlayInstantMix | PlayShuffle
    int? startPositionTicks,
    int? startIndex,
    String? mediaSourceId,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
  }) async {
    final qp = <String, Object?>{
      'playCommand': playCommand,
      'itemIds': itemIds,
      'audioStreamIndex': ?audioStreamIndex,
      'subtitleStreamIndex': ?subtitleStreamIndex,
    };
    if (startPositionTicks != null) {
      qp['startPositionTicks'] = startPositionTicks;
    }
    if (startIndex != null) qp['startIndex'] = startIndex;
    if (mediaSourceId != null) qp['mediaSourceId'] = mediaSourceId;
    await _http.request<void>(
      '/Sessions/${seg(sessionId)}/Playing',
      method: 'POST',
      queryParameters: qp,
    );
  }

  /// POST `/Sessions/{sessionId}/Playing/{command}` — send a
  /// playstate command (Pause, NextTrack, Seek, …) to a remote
  /// session. The accepted values are the server's `PlaystateCommand` enum.
  Future<void> sendPlaystateCommand({
    required String sessionId,
    required String command,
    int? seekPositionTicks,
    String? controllingUserId,
  }) async {
    final qp = <String, Object?>{};
    if (seekPositionTicks != null) {
      qp['seekPositionTicks'] = seekPositionTicks;
    }
    if (controllingUserId != null) {
      qp['controllingUserId'] = controllingUserId;
    }
    await _http.request<void>(
      '/Sessions/${seg(sessionId)}/Playing/${seg(command)}',
      method: 'POST',
      queryParameters: qp,
    );
  }

  /// POST `/Sessions/{sessionId}/System/{command}` — system-level
  /// commands (`GoHome`, `GoToSettings`, `Restart`, …).
  Future<void> sendSystemCommand({
    required String sessionId,
    required String command,
  }) async {
    await _http.request<void>(
      '/Sessions/${seg(sessionId)}/System/${seg(command)}',
      method: 'POST',
    );
  }

  /// POST `/Sessions/{sessionId}/Command/{command}` — general command
  /// shorthand (`VolumeUp`, `VolumeDown`, `Mute`, `Unmute`,
  /// `ToggleMute`, `SetVolume`, `ToggleFullscreen`, …).
  Future<void> sendCommand({
    required String sessionId,
    required String command,
  }) async {
    await _http.request<void>(
      '/Sessions/${seg(sessionId)}/Command/${seg(command)}',
      method: 'POST',
    );
  }

  /// POST `/Sessions/{sessionId}/Command` — full command body, for
  /// commands that take arguments (`SetVolume` with `Volume`,
  /// `SetSubtitleStreamIndex`, `DisplayContent`, …).
  Future<void> sendFullCommand({
    required String sessionId,
    required String name,
    Map<String, Object?> arguments = const {},
  }) async {
    await _http.request<void>(
      '/Sessions/${seg(sessionId)}/Command',
      method: 'POST',
      data: {'Name': name, 'Arguments': arguments},
    );
  }

  /// POST `/Sessions/{sessionId}/Message` — push a banner / toast to
  /// the remote session.
  ///
  /// The message is sent as a JSON `MessageCommand` body (the endpoint
  /// declares no query parameters other than the path `sessionId`):
  /// `Text` is required, `Header` and `TimeoutMs` are optional.
  Future<void> sendMessage({
    required String sessionId,
    required String text,
    String? header,
    int? timeoutMs,
  }) async {
    await _http.request<void>(
      '/Sessions/${seg(sessionId)}/Message',
      method: 'POST',
      data: {'Text': text, 'Header': ?header, 'TimeoutMs': ?timeoutMs},
    );
  }

  /// POST `/Sessions/{sessionId}/Viewing` — instruct a session to
  /// open the detail page of an item (without starting playback).
  Future<void> displayContent({
    required String sessionId,
    required String itemId,
    required String itemType,
    required String itemName,
  }) async {
    await _http.request<void>(
      '/Sessions/${seg(sessionId)}/Viewing',
      method: 'POST',
      queryParameters: {
        'itemId': itemId,
        'itemType': itemType,
        'itemName': itemName,
      },
    );
  }

  // ─── User association (multi-user sessions) ────────────────────────

  /// POST `/Sessions/{sessionId}/User/{userId}` — associate an extra
  /// user with the session (used by shared / family-mode setups).
  Future<void> addUser({
    required String sessionId,
    required String userId,
  }) async {
    await _http.request<void>(
      '/Sessions/${seg(sessionId)}/User/${seg(userId)}',
      method: 'POST',
    );
  }

  /// DELETE `/Sessions/{sessionId}/User/{userId}` — remove the user
  /// association.
  Future<void> removeUser({
    required String sessionId,
    required String userId,
  }) async {
    await _http.request<void>(
      '/Sessions/${seg(sessionId)}/User/${seg(userId)}',
      method: 'DELETE',
    );
  }
}
