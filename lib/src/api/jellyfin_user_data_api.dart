// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import 'jellyfin_url_helpers.dart';

/// Favourites and played flags, plus the unified user-data record.
///
/// Jellyfin 10.11 collapsed the legacy per-user routes
/// (`/Users/{userId}/FavoriteItems/{itemId}`, `/Users/{userId}/PlayedItems/{itemId}`)
/// onto flat paths that pick the user from the access token:
///
///   POST/DELETE `/UserFavoriteItems/{itemId}`
///   POST/DELETE `/UserPlayedItems/{itemId}`
///
/// The wrappers below speak the new shape. Older servers (≤10.9) used
/// the user-scoped form; if you need that compatibility, drop down to
/// the escape hatch.
///
/// {@category User data and images}
class JellyfinUserDataApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinUserDataApi(this._http);

  /// Mark an item as favourite.
  ///
  /// [userId] targets another user's data (admin token only); defaults to
  /// the token's own user when omitted.
  Future<JellyfinUserData> markFavorite({
    required String itemId,
    String? userId,
  }) async {
    return _http.requestJson(
      '/UserFavoriteItems/${seg(itemId)}',
      objectOrEmptyOf(JellyfinUserData.fromJson),
      method: 'POST',
      queryParameters: _userQuery(userId),
    );
  }

  /// Remove favourite mark.
  ///
  /// [userId] targets another user's data (admin token only); defaults to
  /// the token's own user when omitted.
  Future<JellyfinUserData> unmarkFavorite({
    required String itemId,
    String? userId,
  }) async {
    return _http.requestJson(
      '/UserFavoriteItems/${seg(itemId)}',
      objectOrEmptyOf(JellyfinUserData.fromJson),
      method: 'DELETE',
      queryParameters: _userQuery(userId),
    );
  }

  /// Convenience wrapper — calls [markFavorite] or [unmarkFavorite] based on
  /// [isFavorite]. [userId] is threaded through to the underlying call.
  Future<JellyfinUserData> setFavorite({
    required String itemId,
    required bool isFavorite,
    String? userId,
  }) => isFavorite
      ? markFavorite(itemId: itemId, userId: userId)
      : unmarkFavorite(itemId: itemId, userId: userId);

  /// Mark an item as played.
  ///
  /// [datePlayed] backfills when the item was watched (e.g. when syncing from
  /// another device); the server uses the current time when omitted.
  ///
  /// Measured on 12.4: with [datePlayed] every call adds one to the play
  /// count and sets the date of the last play, even to an earlier one.
  /// Without it the count becomes 1 if it was 0, and otherwise stays.
  /// [userId] targets another user's data (admin token only); defaults to
  /// the token's own user when omitted.
  Future<JellyfinUserData> markPlayed({
    required String itemId,
    DateTime? datePlayed,
    String? userId,
  }) async {
    return _http.requestJson(
      '/UserPlayedItems/${seg(itemId)}',
      objectOrEmptyOf(JellyfinUserData.fromJson),
      method: 'POST',
      queryParameters: _userQuery(
        userId,
        extra: datePlayed == null
            ? null
            : {'datePlayed': datePlayed.toUtc().toIso8601String()},
      ),
    );
  }

  /// Remove played mark.
  ///
  /// [userId] targets another user's data (admin token only); defaults to
  /// the token's own user when omitted.
  Future<JellyfinUserData> markUnplayed({
    required String itemId,
    String? userId,
  }) async {
    return _http.requestJson(
      '/UserPlayedItems/${seg(itemId)}',
      objectOrEmptyOf(JellyfinUserData.fromJson),
      method: 'DELETE',
      queryParameters: _userQuery(userId),
    );
  }

  /// Fetch the current user's data for an item (favourite flag,
  /// playback position, play count, last-played date).
  ///
  /// [userId] targets another user's data (admin token only); defaults to
  /// the token's own user when omitted.
  Future<JellyfinUserData> get({required String itemId, String? userId}) async {
    return _http.requestJson(
      '/UserItems/${seg(itemId)}/UserData',
      objectOrEmptyOf(JellyfinUserData.fromJson),
      queryParameters: _userQuery(userId),
    );
  }

  /// `POST /UserItems/{itemId}/Rating?likes={bool}` — update the
  /// current user's rating (like/dislike) on an item. For a rating from
  /// 0 to 10, use [update].
  ///
  /// [userId] targets another user's data (admin token only); defaults to
  /// the token's own user when omitted.
  Future<JellyfinUserData> rate({
    required String itemId,
    required bool likes,
    String? userId,
  }) async {
    return _http.requestJson(
      '/UserItems/${seg(itemId)}/Rating',
      objectOrEmptyOf(JellyfinUserData.fromJson),
      method: 'POST',
      queryParameters: _userQuery(userId, extra: {'likes': likes}),
    );
  }

  /// `DELETE /UserItems/{itemId}/Rating` — clear the user's rating on an
  /// item, and with it the like or dislike.
  ///
  /// [userId] targets another user's data (admin token only); defaults to
  /// the token's own user when omitted.
  Future<JellyfinUserData> clearRating({
    required String itemId,
    String? userId,
  }) async {
    return _http.requestJson(
      '/UserItems/${seg(itemId)}/Rating',
      objectOrEmptyOf(JellyfinUserData.fromJson),
      method: 'DELETE',
      queryParameters: _userQuery(userId),
    );
  }

  /// `POST /UserItems/{itemId}/UserData`: changes the user's data on an
  /// item. Fields that are not sent keep their value on the server.
  ///
  /// Give the fields to change on their own:
  ///
  /// ```dart
  /// await client.userData.update(
  ///   itemId: item.id,
  ///   position: const Duration(minutes: 12),
  /// );
  /// ```
  ///
  /// [userData] sends a whole record: its [JellyfinUserData.playCount],
  /// [JellyfinUserData.isFavorite] and [JellyfinUserData.played] always
  /// go, so a record built in code resets them to what it says. Start from
  /// one the server answered. [raw] sends a map of your own instead. The
  /// single fields are written over either.
  ///
  /// `null` cannot clear a field: it means "not given", to the server too.
  /// To remove a rating, use [clearRating].
  ///
  /// The server derives [likes] from [rating]. [likes] alone sets the
  /// rating to 10 or 1; with both, [rating] wins.
  ///
  /// [userId] targets another user's data (admin token only); defaults to
  /// the token's own user when omitted.
  Future<JellyfinUserData> update({
    required String itemId,
    JellyfinUserData? userData,
    Map<String, Object?>? raw,
    String? userId,
    Duration? position,
    int? playCount,
    bool? isFavorite,
    bool? played,
    bool? likes,
    double? rating,
    DateTime? lastPlayedDate,
  }) async {
    final body = <String, Object?>{
      if (raw != null)
        ...raw
      else if (userData != null) ...{
        'PlaybackPositionTicks': ?userData.playbackPositionTicks,
        'PlayCount': userData.playCount,
        'IsFavorite': userData.isFavorite,
        'Likes': ?userData.likes,
        'LastPlayedDate': ?_date(userData.lastPlayedDate),
        'Played': userData.played,
        'Rating': ?userData.rating,
      },
      if (position != null)
        'PlaybackPositionTicks': position.inMicroseconds * 10,
      'PlayCount': ?playCount,
      'IsFavorite': ?isFavorite,
      'Likes': ?likes,
      'LastPlayedDate': ?_date(lastPlayedDate),
      'Played': ?played,
      'Rating': ?rating,
    };
    // The server applies the rating last: one from the record would undo
    // the `likes` given here.
    if (likes != null && rating == null) body.remove('Rating');
    return _http.requestJson(
      '/UserItems/${seg(itemId)}/UserData',
      objectOrEmptyOf(JellyfinUserData.fromJson),
      method: 'POST',
      data: body,
      queryParameters: _userQuery(userId),
    );
  }

  static String? _date(DateTime? at) => at?.toUtc().toIso8601String();

  /// Builds the `userId` query map shared by every method, defaulting to the
  /// connection's own user when [userId] is null, and merging any [extra]
  /// per-call params (e.g. `likes`, `datePlayed`). Returns `null` when there
  /// is nothing to send.
  Map<String, Object?>? _userQuery(
    String? userId, {
    Map<String, Object?>? extra,
  }) {
    final uid = userId ?? _http.userId;
    final qp = <String, Object?>{'userId': ?uid, ...?extra};
    return qp.isEmpty ? null : qp;
  }
}
