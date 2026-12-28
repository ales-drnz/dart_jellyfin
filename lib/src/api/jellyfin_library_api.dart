// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
/// @docImport '../jellyfin_error_type.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import '../jellyfin_vocabulary.dart';
import 'jellyfin_query_helpers.dart';
import 'jellyfin_url_helpers.dart';

/// `/UserViews` and library-level helpers.
///
/// {@category Library}
class JellyfinLibraryApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinLibraryApi(this._http);

  /// The libraries visible to the current user.
  Future<List<JellyfinView>> userViews() async {
    final userId = _http.userId;
    final res = await _http.request<Map<String, Object?>>(
      '/UserViews',
      queryParameters: {'userId': ?userId},
    );
    final result = JellyfinQueryResult.fromJson(
      res.data ?? const {},
      JellyfinView.fromJson,
    );
    return result.items;
  }

  /// Trigger a library-wide refresh scan (admin only).
  Future<void> refresh() async {
    await _http.request<void>('/Library/Refresh', method: 'POST');
  }

  // ---------------------------------------------------------------------------
  // Item-level reads
  // ---------------------------------------------------------------------------

  /// `GET /Items/{itemId}/Similar` — generic "items similar to this".
  /// Works on any item kind. For type-specific variants see
  /// [similarAlbums], [similarArtists], [similarMovies],
  /// [similarShows], [similarTrailers].
  Future<JellyfinQueryResult<JellyfinItem>> similarItems({
    required String itemId,
    List<String> excludeArtistIds = const [],
    int? limit,
    List<JellyfinItemField> fields = const [],
    String? userId,
  }) async => _similar(
    '/Items/${seg(itemId)}/Similar',
    excludeArtistIds: excludeArtistIds,
    limit: limit,
    fields: fields,
    userId: userId,
  );

  /// `GET /Albums/{itemId}/Similar` — albums the server considers related.
  /// [excludeArtistIds] leaves out the albums of these artists.
  Future<JellyfinQueryResult<JellyfinItem>> similarAlbums({
    required String itemId,
    int? limit,
    List<JellyfinItemField> fields = const [],
    List<String> excludeArtistIds = const [],
  }) async => _similar(
    '/Albums/${seg(itemId)}/Similar',
    excludeArtistIds: excludeArtistIds,
    limit: limit,
    fields: fields,
  );

  /// `GET /Artists/{itemId}/Similar` — related artists.
  Future<JellyfinQueryResult<JellyfinItem>> similarArtists({
    required String itemId,
    int? limit,
    List<JellyfinItemField> fields = const [],
  }) async =>
      _similar('/Artists/${seg(itemId)}/Similar', limit: limit, fields: fields);

  /// `GET /Movies/{itemId}/Similar` — related movies.
  Future<JellyfinQueryResult<JellyfinItem>> similarMovies({
    required String itemId,
    int? limit,
    List<JellyfinItemField> fields = const [],
  }) async =>
      _similar('/Movies/${seg(itemId)}/Similar', limit: limit, fields: fields);

  /// `GET /Shows/{itemId}/Similar` — related TV series.
  Future<JellyfinQueryResult<JellyfinItem>> similarShows({
    required String itemId,
    int? limit,
    List<JellyfinItemField> fields = const [],
  }) async =>
      _similar('/Shows/${seg(itemId)}/Similar', limit: limit, fields: fields);

  /// `GET /Trailers/{itemId}/Similar` — related trailers.
  Future<JellyfinQueryResult<JellyfinItem>> similarTrailers({
    required String itemId,
    int? limit,
    List<JellyfinItemField> fields = const [],
  }) async => _similar(
    '/Trailers/${seg(itemId)}/Similar',
    limit: limit,
    fields: fields,
  );

  /// `GET /Items/{itemId}/Ancestors` — every parent above this item,
  /// from grandparent up to the root library.
  Future<List<JellyfinItem>> ancestors({required String itemId}) async {
    final qp = <String, Object?>{'userId': ?_http.userId};
    return _http.requestJson(
      '/Items/${seg(itemId)}/Ancestors',
      queryParameters: qp,
      listOf(JellyfinItem.fromJson),
    );
  }

  /// `GET /Items/{itemId}/Collections` — every collection (box set)
  /// that includes this item. Powers an "Included in" section on an
  /// item page. Added in Jellyfin 12.0.
  ///
  /// [fields] takes `ItemFields` values to attach to each collection;
  /// [startIndex] and [limit] page the result. The current user id is
  /// sent automatically so the collections carry user data.
  Future<JellyfinQueryResult<JellyfinItem>> collections({
    required String itemId,
    int? startIndex,
    int? limit,
    List<JellyfinItemField> fields = const [],
  }) async => _http.itemPage('/Items/${seg(itemId)}/Collections', {
    'startIndex': ?startIndex,
    'limit': ?limit,
    'fields': fields,
  });

  /// `GET /Items/{itemId}/ThemeMedia` — title-screen theme media
  /// (songs and videos) plus inherited ones, returned together, in the
  /// order of [sortBy].
  Future<JellyfinThemeMedia> themeMedia({
    required String itemId,
    bool inheritFromParent = false,
    List<JellyfinSortField> sortBy = const [],
    bool descending = false,
  }) async {
    final qp = <String, Object?>{
      'inheritFromParent': inheritFromParent,
      ...sorting(sortBy, descending),
      'userId': ?_http.userId,
    };
    return _http.requestJson(
      '/Items/${seg(itemId)}/ThemeMedia',
      queryParameters: qp,
      objectOrEmptyOf(JellyfinThemeMedia.fromJson),
    );
  }

  /// `GET /Items/{itemId}/ThemeSongs` — theme songs only.
  Future<JellyfinQueryResult<JellyfinItem>> themeSongs({
    required String itemId,
    bool inheritFromParent = false,
    List<JellyfinSortField> sortBy = const [],
    bool descending = false,
  }) async => _themeBucket(
    '/Items/${seg(itemId)}/ThemeSongs',
    inheritFromParent,
    sortBy,
    descending,
  );

  /// `GET /Items/{itemId}/ThemeVideos` — theme videos only.
  Future<JellyfinQueryResult<JellyfinItem>> themeVideos({
    required String itemId,
    bool inheritFromParent = false,
    List<JellyfinSortField> sortBy = const [],
    bool descending = false,
  }) async => _themeBucket(
    '/Items/${seg(itemId)}/ThemeVideos',
    inheritFromParent,
    sortBy,
    descending,
  );

  // ---------------------------------------------------------------------------
  // Library-level reads / writes
  // ---------------------------------------------------------------------------

  /// `GET /Items/Counts` — quick tally of items across all libraries.
  Future<JellyfinItemCounts> counts({String? userId, bool? isFavorite}) {
    final qp = <String, Object?>{};
    final u = userId ?? _http.userId;
    if (u != null) qp['userId'] = u;
    if (isFavorite != null) qp['isFavorite'] = isFavorite;
    return _http.requestJson(
      '/Items/Counts',
      queryParameters: qp,
      objectOrEmptyOf(JellyfinItemCounts.fromJson),
    );
  }

  /// `GET /Library/MediaFolders` — every media folder configured on
  /// the server (admin's source-of-truth list, broader than user
  /// views).
  Future<JellyfinQueryResult<JellyfinItem>> mediaFolders({
    bool? isHidden,
  }) async {
    final qp = <String, Object?>{'isHidden': ?isHidden};
    return _http.requestJson(
      '/Library/MediaFolders',
      queryParameters: qp,
      queryResultOf(JellyfinItem.fromJson),
    );
  }

  /// `GET /Library/PhysicalPaths` — every physical path the server
  /// scans. Admin-only.
  Future<List<String>> physicalPaths() async {
    final res = await _http.request<List<Object?>>('/Library/PhysicalPaths');
    final list = res.data ?? const [];
    return [
      for (final e in list)
        if (e is String) e,
    ];
  }

  /// `GET /Libraries/AvailableOptions` — server-side library options
  /// catalog (typed sources, metadata fetchers, …). Used by admin UIs
  /// when configuring a virtual folder. [isNewLibrary] `true` marks as
  /// enabled what the server turns on in a new library.
  Future<JellyfinLibraryAvailableOptions> availableOptions({
    String? libraryContentType,
    bool? isNewLibrary,
  }) {
    final qp = <String, Object?>{'isNewLibrary': ?isNewLibrary};
    if (libraryContentType != null) {
      qp['libraryContentType'] = libraryContentType;
    }
    return _http.requestJson(
      '/Libraries/AvailableOptions',
      queryParameters: qp,
      objectOrEmptyOf(JellyfinLibraryAvailableOptions.fromJson),
    );
  }

  /// `POST /Library/Media/Updated` — notify the server that one or
  /// more media files have changed on disk. Admin-only.
  Future<void> notifyMediaUpdated(
    List<Map<String, Object?>> updatesInfo,
  ) async {
    await _http.request<void>(
      '/Library/Media/Updated',
      method: 'POST',
      data: {'Updates': updatesInfo},
    );
  }

  /// `POST /Library/Movies/Added` — notify the server that a movie was
  /// added, identified by its optional `tmdbId`/`imdbId`. The endpoint
  /// takes only query parameters and no body. Admin-only.
  Future<void> notifyMoviesAdded({String? tmdbId, String? imdbId}) =>
      _notifyExternal('/Library/Movies/Added', tmdbId: tmdbId, imdbId: imdbId);

  /// `POST /Library/Movies/Updated` — counterpart of [notifyMoviesAdded].
  Future<void> notifyMoviesUpdated({String? tmdbId, String? imdbId}) =>
      _notifyExternal(
        '/Library/Movies/Updated',
        tmdbId: tmdbId,
        imdbId: imdbId,
      );

  /// `POST /Library/Series/Added` — notify the server that a series was
  /// added, identified by its optional `tvdbId`. The endpoint takes only
  /// query parameters and no body. Admin-only.
  Future<void> notifySeriesAdded({String? tvdbId}) =>
      _notifyExternal('/Library/Series/Added', tvdbId: tvdbId);

  /// `POST /Library/Series/Updated` — counterpart of [notifySeriesAdded].
  Future<void> notifySeriesUpdated({String? tvdbId}) =>
      _notifyExternal('/Library/Series/Updated', tvdbId: tvdbId);

  // ---------------------------------------------------------------------------
  // Item lifecycle
  // ---------------------------------------------------------------------------

  /// `DELETE /Items/{itemId}` — remove an item (and any files on
  /// disk if the user's policy allows). Admin or owner.
  Future<void> deleteItem({required String itemId}) async {
    await _http.request<void>('/Items/${seg(itemId)}', method: 'DELETE');
  }

  /// `DELETE /Items?ids=...` — bulk delete.
  ///
  /// Sent in groups of 100, because the ids travel in the URL. When a group
  /// fails, the server's error is thrown and the items of the groups before
  /// it are already deleted. A change of user or server between two groups
  /// stops the call with a [JellyfinErrorType.state] error.
  Future<void> deleteItems({required List<String> ids}) async {
    final check = _http.sameSession();
    for (final group in idGroups(ids)) {
      check();
      await _http.request<void>(
        '/Items',
        method: 'DELETE',
        queryParameters: {'ids': group},
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Internal helpers
  // ---------------------------------------------------------------------------

  Future<JellyfinQueryResult<JellyfinItem>> _similar(
    String path, {
    List<String> excludeArtistIds = const [],
    int? limit,
    List<JellyfinItemField> fields = const [],
    String? userId,
  }) => _http.itemPage(path, {
    'userId': ?userId,
    'excludeArtistIds': excludeArtistIds,
    'limit': ?limit,
    'fields': fields,
  });

  Future<JellyfinQueryResult<JellyfinItem>> _themeBucket(
    String path,
    bool inheritFromParent,
    List<JellyfinSortField> sortBy,
    bool descending,
  ) => _http.itemPage(path, {
    'inheritFromParent': inheritFromParent,
    ...sorting(sortBy, descending),
  });

  Future<void> _notifyExternal(
    String path, {
    String? tmdbId,
    String? imdbId,
    String? tvdbId,
  }) async {
    final qp = <String, Object?>{
      'tmdbId': ?tmdbId,
      'imdbId': ?imdbId,
      'tvdbId': ?tvdbId,
    };
    await _http.request<void>(path, method: 'POST', queryParameters: qp);
  }
}
