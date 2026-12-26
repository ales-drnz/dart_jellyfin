// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
/// @docImport 'jellyfin_artists_api.dart';
/// @docImport 'jellyfin_filter_api.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import '../jellyfin_vocabulary.dart';
import 'jellyfin_query_helpers.dart';
import 'jellyfin_url_helpers.dart';

/// `/Items` — the backbone of Jellyfin browsing.
///
/// {@category Library}
class JellyfinItemsApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinItemsApi(this._http);

  /// The `fields` set for playing and inspecting tracks: media sources and
  /// streams (codec, bitrate, the stream to pick), overview, provider ids,
  /// path and the rest of [browseFields].
  ///
  /// It is the expensive one. Measured on Jellyfin 12.0, a track costs
  /// ~3.2 KB with it against ~1.2 KB with [browseFields], and a 500-track
  /// album page was 1.5 MB of JSON that took the server ~230 ms to build —
  /// `MediaSources` and `MediaStreams` are most of both. Use it where those
  /// fields are read (a queue, the track info sheet), not for grids.
  ///
  /// Opt in explicitly: `list(fields: JellyfinItemsApi.musicFields)`.
  /// It is not a default, because `/Items` also serves video and photo
  /// libraries, where these fields are cost without benefit.
  ///
  /// `AlbumPrimaryImageTag` is not here because it is not a field: the
  /// server sends it on every track whose album has a cover, whatever
  /// `fields` says (verified on 12.0). 0.2 listed it; the server ignored it.
  static const List<JellyfinItemField> musicFields = [
    JellyfinItemField.overview,
    JellyfinItemField.genres,
    JellyfinItemField.mediaSources,
    JellyfinItemField.mediaStreams,
    JellyfinItemField.providerIds,
    JellyfinItemField.primaryImageAspectRatio,
    JellyfinItemField.sortName,
    JellyfinItemField.dateCreated,
    JellyfinItemField.childCount,
    JellyfinItemField.parentId,
    JellyfinItemField.path,
    JellyfinItemField.originalTitle,
  ];

  /// The light `fields` set for grids and lists of albums, artists,
  /// playlists and genres: genres, date added, child count (an album's
  /// tracks, an artist's albums), sort name and the cover's aspect ratio.
  /// No media sources, streams, path or overview.
  ///
  /// Image tags (`ImageTags`, `AlbumPrimaryImageTag`) need no field — they
  /// always come — so covers and their versions work with this set too.
  static const List<JellyfinItemField> browseFields = [
    JellyfinItemField.genres,
    JellyfinItemField.dateCreated,
    JellyfinItemField.childCount,
    JellyfinItemField.sortName,
    JellyfinItemField.primaryImageAspectRatio,
  ];

  /// Page through items.
  ///
  /// [includeItemTypes] scopes the result to item kinds
  /// ([JellyfinItemKind.musicAlbum], [JellyfinItemKind.audio], …), [sortBy]
  /// orders it ([JellyfinSortField.sortName], [JellyfinSortField.random],
  /// …) and [filters] narrows it ([JellyfinItemFilter.isFavorite], …).
  /// [sortBy] is only sent when non-empty, and [descending] travels with
  /// it — the server ignores a sort order that has no sort column to apply
  /// it to.
  ///
  /// The narrowing parameters split into id-based and name-based pairs:
  /// [genreIds] / [genres], [studioIds] / [studios],
  /// [albumIds] / [albums], [artistIds] / [artists]. Prefer the id form
  /// — ids come back from [JellyfinFilterApi.facets] and survive a
  /// rename; the name form matches on the stored string. Every one of
  /// them is a `List<String>`, and this wrapper does the encoding: never
  /// pre-join them.
  ///
  /// An empty list, `ids: []` included, means no filter, so it answers the
  /// whole library: to read items you have the ids of, use [byIds].
  ///
  /// [fields] defaults to the empty list, which gives the server's own
  /// default projection. Pass [browseFields] for grids and lists, and
  /// [musicFields] where media sources are read (see their costs).
  ///
  /// [parentId] with [recursive] (the default) scopes albums and tracks to
  /// one library — but **not artists**: with `includeItemTypes:
  /// [JellyfinItemKind.musicArtist]` and a library's id as `parentId`, the
  /// server answers
  /// the artists of every library, a silent widening (verified on 12.0 with
  /// two music libraries, and on 12.2 with a non-music library's id). Below
  /// a library root `parentId` does apply, but artists are not stored
  /// under albums: an album's id answered no artists (12.2). List one
  /// library's `MusicArtist` items with [JellyfinArtistsApi.musicArtists]
  /// or [JellyfinArtistsApi.musicAlbumArtists], which do honour
  /// `parentId`; [JellyfinArtistsApi.list] and
  /// [JellyfinArtistsApi.albumArtists] honour it too, but answer `Person`
  /// items, with ids of their own.
  ///
  /// [enableTotalRecordCount] (default `true`) makes the server count the
  /// whole result set for [JellyfinQueryResult.totalRecordCount] — a second
  /// query on its side. Pass `false` when you page by "a short page is the
  /// last" and never show a total; `totalRecordCount` then reports only
  /// the items in the page.
  Future<JellyfinQueryResult<JellyfinItem>> list({
    String? parentId,
    List<JellyfinItemKind> includeItemTypes = const [],
    List<JellyfinItemKind> excludeItemTypes = const [],
    List<JellyfinMediaType> mediaTypes = const [],
    List<JellyfinSortField> sortBy = const [],
    bool descending = false,
    int startIndex = 0,
    int? limit,
    String? searchTerm,
    List<JellyfinItemFilter> filters = const [],
    List<String> ids = const [],
    List<String> excludeItemIds = const [],
    List<String> genreIds = const [],
    List<String> genres = const [],
    List<String> artistIds = const [],
    List<String> artists = const [],
    List<String> albumArtistIds = const [],
    List<String> contributingArtistIds = const [],
    List<String> albumIds = const [],
    List<String> albums = const [],
    List<String> studioIds = const [],
    List<String> studios = const [],
    List<String> personIds = const [],
    List<String> tags = const [],
    List<String> officialRatings = const [],
    List<int> years = const [],
    String? nameStartsWith,
    bool? isFavorite,
    bool? isPlayed,
    List<JellyfinItemField> fields = const [],
    bool recursive = true,
    bool enableImages = true,
    bool enableUserData = true,
    bool enableTotalRecordCount = true,
    int? imageTypeLimit,
    List<String> enableImageTypes = const [],
  }) async {
    final qp =
        _narrowing(
            parentId: parentId,
            includeItemTypes: includeItemTypes,
            excludeItemTypes: excludeItemTypes,
            mediaTypes: mediaTypes,
            searchTerm: searchTerm,
            filters: filters,
            ids: ids,
            excludeItemIds: excludeItemIds,
            genreIds: genreIds,
            genres: genres,
            artistIds: artistIds,
            artists: artists,
            albumArtistIds: albumArtistIds,
            contributingArtistIds: contributingArtistIds,
            albumIds: albumIds,
            albums: albums,
            studioIds: studioIds,
            studios: studios,
            personIds: personIds,
            tags: tags,
            officialRatings: officialRatings,
            years: years,
            nameStartsWith: nameStartsWith,
            isFavorite: isFavorite,
            isPlayed: isPlayed,
            recursive: recursive,
            enableTotalRecordCount: enableTotalRecordCount,
          )
          ..['startIndex'] = startIndex
          ..['enableImages'] = enableImages
          ..['enableUserData'] = enableUserData;
    if (limit != null) qp['limit'] = limit;
    if (sortBy.isNotEmpty) {
      qp['sortBy'] = sortBy;
      qp['sortOrder'] = descending ? 'Descending' : 'Ascending';
    }
    if (fields.isNotEmpty) qp['fields'] = fields;
    if (imageTypeLimit != null) qp['imageTypeLimit'] = imageTypeLimit;
    if (enableImageTypes.isNotEmpty) qp['enableImageTypes'] = enableImageTypes;

    return _http.requestJson(
      '/Items',
      queryParameters: qp,
      queryResultOf(JellyfinItem.fromJson),
    );
  }

  /// How many items match — without transferring them.
  ///
  /// Sends `limit=0&enableTotalRecordCount=true`, so the server counts
  /// the match set and returns an empty page. Takes the same narrowing
  /// parameters as [list] (minus paging, sorting and field selection),
  /// so any query you can page you can also count.
  Future<int> count({
    String? parentId,
    List<JellyfinItemKind> includeItemTypes = const [],
    List<JellyfinItemKind> excludeItemTypes = const [],
    List<JellyfinMediaType> mediaTypes = const [],
    String? searchTerm,
    List<JellyfinItemFilter> filters = const [],
    List<String> ids = const [],
    List<String> excludeItemIds = const [],
    List<String> genreIds = const [],
    List<String> genres = const [],
    List<String> artistIds = const [],
    List<String> artists = const [],
    List<String> albumArtistIds = const [],
    List<String> contributingArtistIds = const [],
    List<String> albumIds = const [],
    List<String> albums = const [],
    List<String> studioIds = const [],
    List<String> studios = const [],
    List<String> personIds = const [],
    List<String> tags = const [],
    List<String> officialRatings = const [],
    List<int> years = const [],
    String? nameStartsWith,
    bool? isFavorite,
    bool? isPlayed,
    bool recursive = true,
  }) async {
    final qp =
        _narrowing(
            parentId: parentId,
            includeItemTypes: includeItemTypes,
            excludeItemTypes: excludeItemTypes,
            mediaTypes: mediaTypes,
            searchTerm: searchTerm,
            filters: filters,
            ids: ids,
            excludeItemIds: excludeItemIds,
            genreIds: genreIds,
            genres: genres,
            artistIds: artistIds,
            artists: artists,
            albumArtistIds: albumArtistIds,
            contributingArtistIds: contributingArtistIds,
            albumIds: albumIds,
            albums: albums,
            studioIds: studioIds,
            studios: studios,
            personIds: personIds,
            tags: tags,
            officialRatings: officialRatings,
            years: years,
            nameStartsWith: nameStartsWith,
            isFavorite: isFavorite,
            isPlayed: isPlayed,
            recursive: recursive,
            enableTotalRecordCount: true,
          )
          ..['limit'] = 0
          ..['enableImages'] = false
          ..['enableUserData'] = false;

    final res = await _http.request<Map<String, Object?>>(
      '/Items',
      queryParameters: qp,
    );
    final raw = res.data;
    if (raw == null) return 0;
    final v = raw['TotalRecordCount'];
    if (v is int) return v;
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  /// Builds the `/Items` query parameters shared by [list] and [count].
  ///
  /// Lives in one place so the two can never drift apart: whatever
  /// narrows a page also narrows a count. List values are handed to the
  /// transport unjoined — see [JellyfinConnection.request].
  Map<String, Object?> _narrowing({
    required String? parentId,
    required List<JellyfinItemKind> includeItemTypes,
    required List<JellyfinItemKind> excludeItemTypes,
    required List<JellyfinMediaType> mediaTypes,
    required String? searchTerm,
    required List<JellyfinItemFilter> filters,
    required List<String> ids,
    required List<String> excludeItemIds,
    required List<String> genreIds,
    required List<String> genres,
    required List<String> artistIds,
    required List<String> artists,
    required List<String> albumArtistIds,
    required List<String> contributingArtistIds,
    required List<String> albumIds,
    required List<String> albums,
    required List<String> studioIds,
    required List<String> studios,
    required List<String> personIds,
    required List<String> tags,
    required List<String> officialRatings,
    required List<int> years,
    required String? nameStartsWith,
    required bool? isFavorite,
    required bool? isPlayed,
    required bool recursive,
    required bool enableTotalRecordCount,
  }) {
    final qp = <String, Object?>{
      'userId': ?_http.userId,
      'recursive': recursive,
      'enableTotalRecordCount': enableTotalRecordCount,
      'parentId': ?parentId,
    };
    if (includeItemTypes.isNotEmpty) {
      qp['includeItemTypes'] = includeItemTypes;
    }
    if (excludeItemTypes.isNotEmpty) {
      qp['excludeItemTypes'] = excludeItemTypes;
    }
    if (mediaTypes.isNotEmpty) qp['mediaTypes'] = mediaTypes;
    if (searchTerm != null && searchTerm.isNotEmpty) {
      qp['searchTerm'] = searchTerm;
    }
    if (filters.isNotEmpty) qp['filters'] = filters;
    if (ids.isNotEmpty) qp['ids'] = ids;
    if (excludeItemIds.isNotEmpty) qp['excludeItemIds'] = excludeItemIds;
    if (genreIds.isNotEmpty) qp['genreIds'] = genreIds;
    if (genres.isNotEmpty) qp['genres'] = genres;
    if (artistIds.isNotEmpty) qp['artistIds'] = artistIds;
    if (artists.isNotEmpty) qp['artists'] = artists;
    if (albumArtistIds.isNotEmpty) qp['albumArtistIds'] = albumArtistIds;
    if (contributingArtistIds.isNotEmpty) {
      qp['contributingArtistIds'] = contributingArtistIds;
    }
    if (albumIds.isNotEmpty) qp['albumIds'] = albumIds;
    if (albums.isNotEmpty) qp['albums'] = albums;
    if (studioIds.isNotEmpty) qp['studioIds'] = studioIds;
    if (studios.isNotEmpty) qp['studios'] = studios;
    if (personIds.isNotEmpty) qp['personIds'] = personIds;
    if (tags.isNotEmpty) qp['tags'] = tags;
    if (officialRatings.isNotEmpty) qp['officialRatings'] = officialRatings;
    if (years.isNotEmpty) qp['years'] = years;
    if (nameStartsWith != null) qp['nameStartsWith'] = nameStartsWith;
    if (isFavorite != null) qp['isFavorite'] = isFavorite;
    if (isPlayed != null) qp['isPlayed'] = isPlayed;
    return qp;
  }

  /// The items with these ids, in the order of [itemIds]: a saved queue,
  /// or a list of favourites kept by the app.
  ///
  /// An empty list gives an empty list. An id the server does not know, or
  /// that the user may not see, is skipped, so the answer can be shorter
  /// than [itemIds]; an id given twice comes back twice. The ids go in
  /// groups of 100, one request each, all sent at once. If one fails, its
  /// error is thrown.
  ///
  /// [fields] and the other parameters shape each item as in [list].
  Future<List<JellyfinItem>> byIds({
    required List<String> itemIds,
    List<JellyfinItemField> fields = const [],
    bool enableImages = true,
    bool enableUserData = true,
    int? imageTypeLimit,
    List<String> enableImageTypes = const [],
  }) async {
    final wanted = [for (final id in itemIds) _idKey(id)];
    final pages = await Future.wait([
      for (final group in idGroups(wanted.toSet().toList()))
        list(
          ids: group,
          // The server ignores ids it cannot read, and lists everything
          // when none is left: the limit keeps that answer small.
          limit: group.length,
          fields: fields,
          enableImages: enableImages,
          enableUserData: enableUserData,
          enableTotalRecordCount: false,
          imageTypeLimit: imageTypeLimit,
          enableImageTypes: enableImageTypes,
        ),
    ]);
    final found = {
      for (final page in pages)
        for (final item in page.items) _idKey(item.id): item,
    };
    return [for (final id in wanted) ?found[id]];
  }

  /// [id] as the server writes it: a GUID in lower case, without dashes.
  static String _idKey(String id) => id.replaceAll('-', '').toLowerCase();

  /// Single item by id. Returns null on 404.
  ///
  /// `GET /Items/{itemId}` always returns the full `BaseItemDto`; it has
  /// no `fields` parameter, so none is sent. Use [byIds] if you need
  /// server-side field selection.
  Future<JellyfinItem?> byId({required String itemId}) async {
    final userId = _http.userId;
    return _http.requestJsonOrNull(
      '/Items/${seg(itemId)}',
      objectOf(JellyfinItem.fromJson),
      queryParameters: {'userId': ?userId},
    );
  }

  /// "Continue Listening / Watching" — items with playback position > 0.
  ///
  /// A home row needs little of each item: [fields], [imageTypeLimit]
  /// and [enableImageTypes] (say `['Primary']`) trim it, and
  /// [enableTotalRecordCount] `false` skips the count a row does not show.
  /// [enableUserData] `false` leaves out the position, which a resume row
  /// usually draws.
  Future<JellyfinQueryResult<JellyfinItem>> resume({
    String? parentId,
    List<JellyfinMediaType> mediaTypes = const [],
    int startIndex = 0,
    int? limit,
    List<JellyfinItemField> fields = const [],
    int? imageTypeLimit,
    List<String> enableImageTypes = const [],
    bool enableUserData = true,
    bool enableTotalRecordCount = true,
  }) async {
    final userId = _http.userId;
    final qp = <String, Object?>{
      'userId': ?userId,
      'startIndex': startIndex,
      'enableImages': true,
      'enableUserData': enableUserData,
      'limit': ?limit,
      'parentId': ?parentId,
      if (mediaTypes.isNotEmpty) 'mediaTypes': mediaTypes,
      if (fields.isNotEmpty) 'fields': fields,
      'imageTypeLimit': ?imageTypeLimit,
      if (enableImageTypes.isNotEmpty) 'enableImageTypes': enableImageTypes,
      if (!enableTotalRecordCount) 'enableTotalRecordCount': false,
    };
    return _http.requestJson(
      '/UserItems/Resume',
      queryParameters: qp,
      queryResultOf(JellyfinItem.fromJson),
    );
  }

  /// `GET /Items/Root` — the user's root folder. Returned as a
  /// single [JellyfinItem]; treat it as the "Home" parent.
  Future<JellyfinItem?> root() async {
    final userId = _http.userId;
    final res = await _http.request<Map<String, Object?>>(
      '/Items/Root',
      queryParameters: {'userId': ?userId},
    );
    final data = res.data;
    if (data == null) return null;
    return JellyfinItem.fromJson(data);
  }

  /// `GET /Items/{itemId}/Intros` — pre-roll items (intros/trailers
  /// the server schedules ahead of this item).
  Future<JellyfinQueryResult<JellyfinItem>> intros({
    required String itemId,
  }) async {
    final userId = _http.userId;
    return _http.requestJson(
      '/Items/${seg(itemId)}/Intros',
      queryParameters: {'userId': ?userId},
      queryResultOf(JellyfinItem.fromJson),
    );
  }

  /// `GET /Items/{itemId}/LocalTrailers` — every local trailer file
  /// attached to the item (returned as a flat list).
  Future<List<JellyfinItem>> localTrailers({required String itemId}) async {
    final userId = _http.userId;
    return _http.requestJson(
      '/Items/${seg(itemId)}/LocalTrailers',
      queryParameters: {'userId': ?userId},
      listOf(JellyfinItem.fromJson),
    );
  }

  /// `POST /Items/{itemId}/Refresh` — trigger a metadata + image
  /// refresh on a single item. Admin / library editor.
  Future<void> refresh({
    required String itemId,
    String metadataRefreshMode = 'Default',
    String imageRefreshMode = 'Default',
    bool replaceAllMetadata = false,
    bool replaceAllImages = false,
    bool regenerateTrickplay = false,
  }) async {
    await _http.request<void>(
      '/Items/${seg(itemId)}/Refresh',
      method: 'POST',
      queryParameters: {
        'metadataRefreshMode': metadataRefreshMode,
        'imageRefreshMode': imageRefreshMode,
        'replaceAllMetadata': replaceAllMetadata,
        'replaceAllImages': replaceAllImages,
        'regenerateTrickplay': regenerateTrickplay,
      },
    );
  }

  /// `POST /Items/{itemId}` — replace an item's metadata.
  /// [body] is the full `BaseItemDto` shape: the fields it leaves out are
  /// cleared. Start from the item read with `JellyfinClient.keepRaw` on, or
  /// from `request()` on `/Items/{itemId}`, and change what you need.
  Future<void> updateMetadata({
    required String itemId,
    required Map<String, Object?> body,
  }) async {
    await _http.request<void>(
      '/Items/${seg(itemId)}',
      method: 'POST',
      data: body,
    );
  }

  /// `POST /Items/{itemId}/ContentType?contentType={type}` — change
  /// an item's content type (e.g. promote a folder to a series).
  Future<void> updateContentType({
    required String itemId,
    required String contentType,
  }) async {
    await _http.request<void>(
      '/Items/${seg(itemId)}/ContentType',
      method: 'POST',
      queryParameters: {'contentType': contentType},
    );
  }

  /// `GET /Items/{itemId}/MetadataEditor` — info needed to populate
  /// the "Edit metadata" UI (parental ratings, countries, cultures,
  /// external id providers, content types).
  Future<JellyfinMetadataEditorInfo> metadataEditorInfo({
    required String itemId,
  }) async => _http.requestJson(
    '/Items/${seg(itemId)}/MetadataEditor',
    objectOrEmptyOf(JellyfinMetadataEditorInfo.fromJson),
  );

  /// `GET /Items/{itemId}/Download` — direct download URL (signed
  /// with the session token) for the item's primary media file.
  /// Returns the URL string; pass it to `downloadToFile`
  /// (`package:dart_jellyfin/io.dart`) or [JellyfinClient.requestStream] to
  /// stream it to disk.
  String downloadUrl({required String itemId}) {
    return '${_http.requireBaseUrl()}/Items/${seg(itemId)}/Download'
        '${_http.apiKeyQuery}';
  }

  /// `GET /Items/{itemId}/File` — same as [downloadUrl] but the
  /// upstream operation is `GetFile`. Some clients honour
  /// `Content-Disposition` here for original filename.
  String fileUrl({required String itemId}) {
    return '${_http.requireBaseUrl()}/Items/${seg(itemId)}/File${_http.apiKeyQuery}';
  }

  /// `GET /Items/{itemId}/SpecialFeatures` — bonus content (deleted
  /// scenes, behind-the-scenes, etc.) attached to a movie or show.
  Future<List<JellyfinItem>> specialFeatures({required String itemId}) async {
    final userId = _http.userId;
    return _http.requestJson(
      '/Items/${seg(itemId)}/SpecialFeatures',
      queryParameters: {'userId': ?userId},
      listOf(JellyfinItem.fromJson),
    );
  }

  /// Latest additions (`/Items/Latest`).
  ///
  /// [isPlayed] is an optional play-state filter: leave it `null` (the
  /// default) to get all recent items regardless of play state, `true`
  /// for only-played, or `false` for only-unplayed. Omitting it matches
  /// the server's `GetLatestMedia` default of returning every play state.
  ///
  /// [fields], [imageTypeLimit] and [enableImageTypes] trim each item for
  /// a home row; [enableUserData] `false` leaves out the play state.
  /// `imageTypeLimit: 1, enableImageTypes: ['Primary']` with
  /// `enableUserData: false` made a 12.4 answer 23% lighter.
  Future<List<JellyfinItem>> latest({
    String? parentId,
    List<JellyfinItemKind> includeItemTypes = const [],
    int limit = 20,
    bool? isPlayed,
    List<JellyfinItemField> fields = const [],
    int? imageTypeLimit,
    List<String> enableImageTypes = const [],
    bool enableUserData = true,
  }) async {
    final userId = _http.userId;
    final qp = <String, Object?>{
      'userId': ?userId,
      'limit': limit,
      'parentId': ?parentId,
      if (fields.isNotEmpty) 'fields': fields,
      'imageTypeLimit': ?imageTypeLimit,
      if (enableImageTypes.isNotEmpty) 'enableImageTypes': enableImageTypes,
      if (!enableUserData) 'enableUserData': false,
    };
    if (includeItemTypes.isNotEmpty) {
      qp['includeItemTypes'] = includeItemTypes;
    }
    if (isPlayed != null) qp['isPlayed'] = isPlayed;
    return _http.requestJson(
      '/Items/Latest',
      queryParameters: qp,
      listOf(JellyfinItem.fromJson),
    );
  }
}
