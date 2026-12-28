// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
/// @docImport '../jellyfin_error_type.dart';
/// @docImport 'jellyfin_items_api.dart';
library;

import 'dart:async';

import 'package:meta/meta.dart';

import '../jellyfin_connection.dart';
import '../jellyfin_exception.dart';
import '../jellyfin_json.dart' show kept;
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import '../jellyfin_vocabulary.dart';
import 'jellyfin_query_helpers.dart';
import 'jellyfin_url_helpers.dart';

/// `/Playlists/*`.
///
/// Jellyfin 12.2 loses a rename that reaches a playlist within about half
/// a second of a change to its entries, and still answers success (see
/// [rename]). This class remembers when it last changed each playlist's
/// entries and holds [rename] / [update] back until [renameSettle] has
/// passed since; [delete] waits too. Only writes made through this
/// instance are known: a change from another client, or another
/// [JellyfinClient], is not.
///
/// {@category Playlists}
class JellyfinPlaylistsApi {
  /// How long after an entry write [rename], [update] and [delete] wait
  /// before they are sent. Jellyfin 12.2 lost every rename sent at once
  /// after an add and none sent 0.5 s or more later; this keeps a margin.
  /// 12.4 still does: six of six renames sent at once were lost, and none
  /// sent 0.1 s or more later.
  static const Duration renameSettle = Duration(seconds: 1);

  final JellyfinConnection _http;

  /// The entry writes [rename], [update] and [delete] wait out. Shared by
  /// a client and its `withCancelToken` views: the server does not care
  /// which of them wrote.
  final _EntryWrites _writes;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinPlaylistsApi(this._http) : _writes = _EntryWrites();

  /// The playlists of a `withCancelToken` view: its own connection, and
  /// the entry writes of [parent].
  @internal
  JellyfinPlaylistsApi.sharing(this._http, JellyfinPlaylistsApi parent)
    : _writes = parent._writes;

  static List<Map<String, Object?>> _shares(
    List<JellyfinPlaylistUserPermission> users,
  ) => [
    for (final user in users) {'UserId': user.userId, 'CanEdit': user.canEdit},
  ];

  void _wroteEntries(String playlistId) =>
      _writes.at[playlistId] = _writes.clock.elapsed;

  /// Waits out what is left of [renameSettle] since the last entry write
  /// to [playlistId]; returns at once when there was none. A cancel token
  /// on the connection ends the wait: the request that follows then fails
  /// as cancelled.
  Future<void> _settle(String playlistId) async {
    final at = _writes.at[playlistId];
    if (at == null) return;
    final left = renameSettle - (_writes.clock.elapsed - at);
    if (left > Duration.zero) {
      final timer = Completer<void>();
      final t = Timer(left, timer.complete);
      final token = _http.scopeToken;
      await Future.any([timer.future, ?token?.whenCancelled]);
      t.cancel();
    }
    // Another entry write may have landed while this one waited.
    if (_writes.at[playlistId] == at) _writes.at.remove(playlistId);
  }

  /// Create a new playlist for the current user.
  ///
  /// [mediaType] is one of `'Audio' | 'Video' | 'Photo' | 'Book'` —
  /// scopes which items can be added later. Pass `'Audio'` for music.
  /// [users] shares it with others from the start.
  Future<JellyfinItem> create({
    required String name,
    String mediaType = 'Audio',
    List<String> itemIds = const [],
    bool isPublic = false,
    List<JellyfinPlaylistUserPermission> users = const [],
  }) async {
    final userId = _http.userId;
    // POST returns `{ Id: "..." }`; an answer without the id is a parse
    // error. The item is built here so the caller has one to display.
    final (id, data) = await _http.requestJson(
      '/Playlists',
      requiredObjectOf((json) => ('${json['Id']}', json), keys: const ['Id']),
      method: 'POST',
      data: {
        'Name': name,
        'UserId': ?userId,
        'MediaType': mediaType,
        'IsPublic': isPublic,
        if (itemIds.isNotEmpty) 'Ids': itemIds,
        if (users.isNotEmpty) 'Users': _shares(users),
      },
    );
    if (itemIds.isNotEmpty) _wroteEntries(id);
    return JellyfinItem(
      id: id,
      name: name,
      type: JellyfinItemKind.playlist,
      mediaType: mediaType,
      albumArtists: const [],
      artists: const [],
      artistItems: const [],
      mediaSources: const [],
      mediaStreams: const [],
      isFolder: true,
      hasLyrics: false,
      genres: const [],
      tags: const [],
      imageTags: const {},
      backdropImageTags: const [],
      imageBlurHashes: const {},
      raw: kept(data),
    );
  }

  /// Items in a playlist (`/Playlists/{id}/Items`).
  ///
  /// [fields] defaults to the empty list — the server's own projection.
  /// Playlists hold video as readily as audio, so pass
  /// [JellyfinItemsApi.musicFields] when you want the music set.
  ///
  /// A page of a long playlist costs the server nearly as much as the whole:
  /// 5 s for 100 of 5,000 tracks on 12.4. [info] with
  /// [JellyfinItemsApi.byIds] read them in 0.7 s; the Playlists topic shows
  /// how.
  Future<JellyfinQueryResult<JellyfinItem>> items({
    required String playlistId,
    int startIndex = 0,
    int? limit,
    List<JellyfinItemField> fields = const [],
    bool enableImages = true,
    bool enableUserData = true,
    int? imageTypeLimit,
    List<String> enableImageTypes = const [],
  }) async => _http.itemPage('/Playlists/${seg(playlistId)}/Items', {
    'startIndex': startIndex,
    'fields': fields,
    'limit': ?limit,
    if (!enableImages) 'enableImages': false,
    if (!enableUserData) 'enableUserData': false,
    'imageTypeLimit': ?imageTypeLimit,
    'enableImageTypes': enableImageTypes,
  });

  /// Add items to a playlist, in the order of [itemIds]: at its end, or
  /// before the entry number [position], where `0` is the first.
  ///
  /// The ids travel in the URL, so they go in groups of 100, one request
  /// after the other: from the last group to the first with a [position], so
  /// that an album, which adds each of its tracks, moves nothing out of place.
  /// When a group fails, the server's error is thrown and the groups already
  /// sent are in the playlist: read [items] before you try again. A new playlist takes any number of ids in one request
  /// with [create]. A change of user or server between two groups stops the
  /// call with a [JellyfinErrorType.state] error.
  Future<void> addItems({
    required String playlistId,
    required List<String> itemIds,
    int? position,
  }) async {
    final userId = _http.userId;
    final check = _http.sameSession();
    final groups = idGroups(itemIds).toList();
    for (final group in position == null ? groups : groups.reversed) {
      check();
      await _http.request<void>(
        '/Playlists/${seg(playlistId)}/Items',
        method: 'POST',
        queryParameters: {
          'ids': group,
          'position': ?position,
          'userId': ?userId,
        },
      );
      _wroteEntries(playlistId);
    }
  }

  /// Remove entries by their [JellyfinItem.playlistItemId].
  ///
  /// On Jellyfin 12.2 an entry id is the item id, so this removes *every*
  /// copy of a track listed more than once (verified) — the server cannot
  /// remove a single copy.
  ///
  /// Sent in groups of 100, like [addItems]: when one fails, the groups
  /// before it are already removed.
  Future<void> removeItems({
    required String playlistId,
    required List<JellyfinPlaylistEntryId> entryIds,
  }) async {
    final check = _http.sameSession();
    for (final group in idGroups(entryIds)) {
      check();
      await _http.request<void>(
        '/Playlists/${seg(playlistId)}/Items',
        method: 'DELETE',
        queryParameters: {'entryIds': group},
      );
      _wroteEntries(playlistId);
    }
  }

  /// Delete the playlist itself — Jellyfin treats playlists as items, so
  /// it's `DELETE /Items/{id}`.
  ///
  /// Waits like [rename] after a recent entry write by this instance:
  /// Jellyfin 12.2 deletes the playlist but then saves the pending entry
  /// change, which writes its `playlist.xml` back to disk, an orphan a
  /// later library scan may bring back.
  Future<void> delete({required String playlistId}) async {
    final check = _http.sameSession();
    await _settle(playlistId);
    check();
    await _http.request<void>('/Items/${seg(playlistId)}', method: 'DELETE');
    _writes.at.remove(playlistId);
  }

  /// Rename a playlist.
  ///
  /// Jellyfin 12.2 loses a rename that arrives within about half a second
  /// of a write that changed the playlist's entries — [create] with
  /// `itemIds`, [addItems] — and still answers success: the server saves
  /// the entry change to the playlist file after answering, over the new
  /// name. A read right after the rename still shows the new name; the
  /// old one returns a moment later. Measured: 10 of 10 renames sent at
  /// once after an add were lost, none of 16 with a gap of 0.5–4 s, none
  /// sent on their own.
  ///
  /// So when this instance changed the playlist's entries — [create] with
  /// `itemIds`, [addItems], [removeItems], [moveItem], [update] with
  /// `ids` — less than [renameSettle] ago, the rename waits out the rest
  /// first; otherwise it is sent at once. An entry change made by another
  /// client is not known here and can still win.
  ///
  /// When the user or the server changes during the wait, nothing is sent
  /// and it throws a [JellyfinException] of type
  /// [JellyfinErrorType.state]. So do [delete] and [update].
  Future<void> rename({
    required String playlistId,
    required String name,
  }) async {
    final check = _http.sameSession();
    await _settle(playlistId);
    check();
    // /Playlists/{id} POST with a new name updates the playlist.
    await _http.request<void>(
      '/Playlists/${seg(playlistId)}',
      method: 'POST',
      data: {'Name': name},
    );
  }

  /// `GET /Items/{playlistId}` — fetch the playlist's item metadata
  /// (name, type, child/item count, etc.).
  ///
  /// Jellyfin treats playlists as items, so the full [JellyfinItem] is
  /// served from `/Items/{id}` (a `BaseItemDto`). The `/Playlists/{id}`
  /// endpoint returns a `PlaylistDto` (only `OpenAccess`, `Shares`,
  /// `ItemIds`) and carries none of these fields: that one is [info].
  ///
  /// `null` when no item has that id (a `404`).
  Future<JellyfinItem?> byId({required String playlistId}) async =>
      _http.requestJsonOrNull(
        '/Items/${seg(playlistId)}',
        objectOf(JellyfinItem.fromJson),
      );

  /// `GET /Playlists/{playlistId}` — whether the playlist is public, the
  /// users it is shared with and the ids of its entries. `null` when
  /// there is no such playlist (a `404`).
  ///
  /// The only read of the flag [update] writes with `isPublic`: the item
  /// [byId] answers does not carry it. On 12.4 it answered for a playlist
  /// where [users] answered a `403`.
  Future<JellyfinPlaylistInfo?> info({required String playlistId}) async =>
      _http.requestJsonOrNull(
        '/Playlists/${seg(playlistId)}',
        objectOf(JellyfinPlaylistInfo.fromJson),
      );

  /// `POST /Playlists/{playlistId}` — update playlist metadata
  /// (name, IsPublic flag, ids order). Accepts any subset of the
  /// fields the server understands.
  ///
  /// Waits like [rename] after a recent entry write by this instance, so
  /// a [name] is not lost; [ids] replaces the entries and counts as one.
  /// [users] replaces the people the playlist is shared with.
  Future<void> update({
    required String playlistId,
    String? name,
    bool? isPublic,
    List<String>? ids,
    List<JellyfinPlaylistUserPermission>? users,
    Map<String, Object?> extra = const {},
  }) async {
    final body = <String, Object?>{
      'Name': ?name,
      'IsPublic': ?isPublic,
      'Ids': ?ids,
      if (users != null) 'Users': _shares(users),
      ...extra,
    };
    final check = _http.sameSession();
    await _settle(playlistId);
    check();
    await _http.request<void>(
      '/Playlists/${seg(playlistId)}',
      method: 'POST',
      data: body,
    );
    if (ids != null) _wroteEntries(playlistId);
  }

  /// `POST /Playlists/{playlistId}/Items/{itemId}/Move/{newIndex}` —
  /// reorder one entry. [playlistItemId] is the entry's
  /// [JellyfinItem.playlistItemId] — on 12.2 the item id, so with a track
  /// listed twice the first copy moves (verified).
  ///
  /// A move is an entry write: a [rename] right after it waits (see
  /// [renameSettle]).
  Future<void> moveItem({
    required String playlistId,
    required JellyfinPlaylistEntryId playlistItemId,
    required int newIndex,
  }) async {
    await _http.request<void>(
      '/Playlists/${seg(playlistId)}/Items/${seg(playlistItemId)}/Move/$newIndex',
      method: 'POST',
    );
    _wroteEntries(playlistId);
  }

  /// `GET /Playlists/{playlistId}/Users` — list users with access to
  /// a shared playlist, as [JellyfinPlaylistUserPermission]s (user id and
  /// `canEdit`); resolve display names separately via the users API if
  /// needed.
  Future<List<JellyfinPlaylistUserPermission>> users({
    required String playlistId,
  }) async => _http.requestJson(
    '/Playlists/${seg(playlistId)}/Users',
    listOf(JellyfinPlaylistUserPermission.fromJson),
  );

  /// `GET /Playlists/{playlistId}/Users/{userId}` — one user's
  /// access record for a playlist; `null` for an empty answer.
  Future<JellyfinPlaylistUserPermission?> userAccess({
    required String playlistId,
    required String userId,
  }) async => _http.requestJson(
    '/Playlists/${seg(playlistId)}/Users/${seg(userId)}',
    objectOf(JellyfinPlaylistUserPermission.fromJson),
  );

  /// `POST /Playlists/{playlistId}/Users/{userId}` — grant or update a
  /// user's access to a shared playlist. The `CanEdit` flag is sent in the
  /// JSON body (`UpdatePlaylistUserDto`), not as a query parameter.
  Future<void> setUserAccess({
    required String playlistId,
    required String userId,
    required bool canEdit,
  }) async {
    await _http.request<void>(
      '/Playlists/${seg(playlistId)}/Users/${seg(userId)}',
      method: 'POST',
      data: {'CanEdit': canEdit},
    );
  }

  /// `DELETE /Playlists/{playlistId}/Users/{userId}` — revoke a
  /// user's access.
  Future<void> removeUserAccess({
    required String playlistId,
    required String userId,
  }) async {
    await _http.request<void>(
      '/Playlists/${seg(playlistId)}/Users/${seg(userId)}',
      method: 'DELETE',
    );
  }
}

/// When each playlist's entries were last written.
final class _EntryWrites {
  /// Monotonic clock for [at].
  final Stopwatch clock = Stopwatch()..start();

  /// Playlist id → [clock] time of the last entry write answered.
  final Map<String, Duration> at = {};
}
