// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
/// @docImport 'jellyfin_instant_mix_api.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_vocabulary.dart';
import 'jellyfin_items_api.dart';
import 'jellyfin_lookup_helpers.dart';
import 'jellyfin_persons_api.dart';
import 'jellyfin_query_helpers.dart';

/// Music artists, through the people routes.
///
/// Jellyfin 12 stores music artists as people and marks `GET /Artists`,
/// `/Artists/AlbumArtists` and `/Artists/{name}` obsolete in favour of
/// `GET /Persons` and `/Persons/{name}`. This sub-API asks those routes,
/// as Jellyfin Web 12 does for its Artists and Album Artists tabs:
/// [list] filters people by the `Artist` kind, [albumArtists] by
/// `AlbumArtist`, and [byName] looks up an artist.
///
/// The answers are `Person` items. Measured on 12.4:
///
/// * a person id filters tracks and albums like an artist id:
///   `items.list(artistIds: [person.id])` and `albumArtistIds:` answer
///   the artist's music;
/// * scoped by `parentId`, the lists name the same artists as
///   `/Artists` and `/Artists/AlbumArtists`, and `totalRecordCount`
///   counts every match, not the page;
/// * `isFavorite` and `filters` read the person's own user data: an
///   artist marked favourite through its `MusicArtist` id is not a
///   favourite person;
/// * a person id seeds an empty instant mix, and the person carries no
///   MusicBrainz id. For those, use the `MusicArtist` item: a track's
///   `artistItems` and `albumArtistItems`, or
///   `items.list(includeItemTypes: [JellyfinItemKind.musicArtist])`, see
///   [JellyfinInstantMixApi.fromArtist].
///
/// `/Persons` has no sort, genre or year filter: it answers by name.
/// [musicArtists] and [musicAlbumArtists] list the `MusicArtist` items of
/// one library instead, sorted and filtered by the server, through the
/// `/Artists` routes. For a music app they are the better choice. Jellyfin
/// takes the obsolete mark off these routes in 12.5, until `/Persons` can
/// do the same.
/// [JellyfinItemsApi.list] with `includeItemTypes:
/// [JellyfinItemKind.musicArtist]` sorts and pages `MusicArtist` items
/// too, but ignores `parentId`.
///
/// {@category Library}
class JellyfinArtistsApi {
  final JellyfinConnection _http;
  final JellyfinPersonsApi _persons;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinArtistsApi(this._http) : _persons = JellyfinPersonsApi(_http);

  /// `GET /Persons?personTypes=Artist` — the people credited as artist
  /// on a track.
  ///
  /// [parentId] scopes the list to one library; without it the server
  /// also answers people from other libraries. [nameStartsWith],
  /// [nameStartsWithOrGreater] and [nameLessThan] drive an alphabet
  /// picker; [startIndex] and [limit] page it.
  ///
  /// A [searchTerm] with an accent or in Cyrillic finds nobody, and
  /// [nameStartsWith] misses the names that begin that way (12.4): the server
  /// takes the accents off what you ask for, but not off the names of people.
  /// Search with [musicArtists] or [JellyfinItemsApi.list] instead.
  Future<JellyfinQueryResult<JellyfinItem>> list({
    String? parentId,
    String? searchTerm,
    int startIndex = 0,
    int? limit,
    String? nameStartsWith,
    String? nameStartsWithOrGreater,
    String? nameLessThan,
    List<JellyfinItemField> fields = const [],
    List<JellyfinItemFilter> filters = const [],
    bool? isFavorite,
    bool enableUserData = true,
    int? imageTypeLimit,
    List<String> enableImageTypes = const [],
    bool enableImages = true,
  }) => _persons.list(
    personTypes: const ['Artist'],
    parentId: parentId,
    searchTerm: searchTerm,
    startIndex: startIndex,
    limit: limit,
    nameStartsWith: nameStartsWith,
    nameStartsWithOrGreater: nameStartsWithOrGreater,
    nameLessThan: nameLessThan,
    fields: fields,
    filters: filters,
    isFavorite: isFavorite,
    enableUserData: enableUserData,
    imageTypeLimit: imageTypeLimit,
    enableImageTypes: enableImageTypes,
    enableImages: enableImages,
  );

  /// `GET /Persons?personTypes=AlbumArtist` — the people credited as
  /// album artist. The right call for an "Artists" tab in a music UI.
  ///
  /// Takes the same parameters as [list].
  Future<JellyfinQueryResult<JellyfinItem>> albumArtists({
    String? parentId,
    String? searchTerm,
    int startIndex = 0,
    int? limit,
    String? nameStartsWith,
    String? nameStartsWithOrGreater,
    String? nameLessThan,
    List<JellyfinItemField> fields = const [],
    List<JellyfinItemFilter> filters = const [],
    bool? isFavorite,
    bool enableUserData = true,
    int? imageTypeLimit,
    List<String> enableImageTypes = const [],
    bool enableImages = true,
  }) => _persons.list(
    personTypes: const ['AlbumArtist'],
    parentId: parentId,
    searchTerm: searchTerm,
    startIndex: startIndex,
    limit: limit,
    nameStartsWith: nameStartsWith,
    nameStartsWithOrGreater: nameStartsWithOrGreater,
    nameLessThan: nameLessThan,
    fields: fields,
    filters: filters,
    isFavorite: isFavorite,
    enableUserData: enableUserData,
    imageTypeLimit: imageTypeLimit,
    enableImageTypes: enableImageTypes,
    enableImages: enableImages,
  );

  /// `GET /Artists` — the `MusicArtist` items credited as artist on a
  /// track, as Jellyfin Web 10 listed them.
  ///
  /// The ids are those of the `MusicArtist` items, the ones
  /// `items.list(includeItemTypes: [JellyfinItemKind.musicArtist])`,
  /// a track's `artistItems` and [JellyfinInstantMixApi.fromArtist] use:
  /// [isFavorite] and [filters] read the artist's own user data, and the
  /// item carries its MusicBrainz id. [parentId] scopes the list to one
  /// library, which `/Items` ignores for `MusicArtist` (measured on 12.0
  /// and 12.4 with two music libraries). [sortBy] and [descending] order
  /// it; [genreIds], [genres] and [years] narrow it to the artists with a
  /// track that matches. [studioIds], [studios] and [tags] look at the artist
  /// itself, so the tag of a track does not count; [officialRatings] counts
  /// the tracks' own too.
  ///
  /// [includeItemTypes], [excludeItemTypes] and [mediaTypes] look at what the
  /// artist made, not at the artist: `[JellyfinItemKind.musicVideo]` lists
  /// the ones with a music video. [nameStartsWithOrGreater] and
  /// [nameLessThan] give one stretch of the alphabet.
  ///
  /// [imageTypeLimit] and [enableImageTypes] trim the image tags and
  /// blurhashes of each row.
  /// [enableTotalRecordCount] `false` skips the count of every matching
  /// row, a second query on the server for each page: pass it when paging
  /// or when the total is not shown. `totalRecordCount` then reads `0`.
  ///
  /// Jellyfin 12.0 to 12.4 mark `/Artists` obsolete in favour of `/Persons`
  /// ([list]) and answer it all the same. 12.5 takes the mark off.
  Future<JellyfinQueryResult<JellyfinItem>> musicArtists({
    String? parentId,
    String? searchTerm,
    int startIndex = 0,
    int? limit,
    List<JellyfinSortField> sortBy = const [],
    bool descending = false,
    List<JellyfinItemField> fields = const [],
    List<JellyfinItemFilter> filters = const [],
    bool? isFavorite,
    List<String> genreIds = const [],
    List<String> genres = const [],
    List<int> years = const [],
    String? nameStartsWith,
    bool enableUserData = true,
    bool enableImages = true,
    int? imageTypeLimit,
    List<String> enableImageTypes = const [],
    bool enableTotalRecordCount = true,
    List<JellyfinItemKind> includeItemTypes = const [],
    List<JellyfinItemKind> excludeItemTypes = const [],
    List<JellyfinMediaType> mediaTypes = const [],
    List<String> studioIds = const [],
    List<String> studios = const [],
    List<String> tags = const [],
    List<String> officialRatings = const [],
    String? nameStartsWithOrGreater,
    String? nameLessThan,
  }) => _http.itemPage('/Artists', {
    'startIndex': startIndex,
    'enableUserData': enableUserData,
    'enableImages': enableImages,
    'parentId': ?parentId,
    'searchTerm': ?searchTerm,
    'limit': ?limit,
    ...sorting(sortBy, descending),
    'fields': fields,
    'filters': filters,
    'isFavorite': ?isFavorite,
    'nameStartsWith': ?nameStartsWith,
    'imageTypeLimit': ?imageTypeLimit,
    'enableImageTypes': enableImageTypes,
    if (!enableTotalRecordCount) 'enableTotalRecordCount': false,
    'genreIds': genreIds,
    'genres': genres,
    'years': years,
    'includeItemTypes': includeItemTypes,
    'excludeItemTypes': excludeItemTypes,
    'mediaTypes': mediaTypes,
    'studioIds': studioIds,
    'studios': studios,
    'tags': tags,
    'officialRatings': officialRatings,
    'nameStartsWithOrGreater': ?nameStartsWithOrGreater,
    'nameLessThan': ?nameLessThan,
  });

  /// `GET /Artists/AlbumArtists` — the `MusicArtist` items credited as
  /// album artist, the ones with an album of their own.
  ///
  /// Takes the same parameters as [musicArtists].
  Future<JellyfinQueryResult<JellyfinItem>> musicAlbumArtists({
    String? parentId,
    String? searchTerm,
    int startIndex = 0,
    int? limit,
    List<JellyfinSortField> sortBy = const [],
    bool descending = false,
    List<JellyfinItemField> fields = const [],
    List<JellyfinItemFilter> filters = const [],
    bool? isFavorite,
    List<String> genreIds = const [],
    List<String> genres = const [],
    List<int> years = const [],
    String? nameStartsWith,
    bool enableUserData = true,
    bool enableImages = true,
    int? imageTypeLimit,
    List<String> enableImageTypes = const [],
    bool enableTotalRecordCount = true,
    List<JellyfinItemKind> includeItemTypes = const [],
    List<JellyfinItemKind> excludeItemTypes = const [],
    List<JellyfinMediaType> mediaTypes = const [],
    List<String> studioIds = const [],
    List<String> studios = const [],
    List<String> tags = const [],
    List<String> officialRatings = const [],
    String? nameStartsWithOrGreater,
    String? nameLessThan,
  }) => _http.itemPage('/Artists/AlbumArtists', {
    'startIndex': startIndex,
    'enableUserData': enableUserData,
    'enableImages': enableImages,
    'parentId': ?parentId,
    'searchTerm': ?searchTerm,
    'limit': ?limit,
    ...sorting(sortBy, descending),
    'fields': fields,
    'filters': filters,
    'isFavorite': ?isFavorite,
    'nameStartsWith': ?nameStartsWith,
    'imageTypeLimit': ?imageTypeLimit,
    'enableImageTypes': enableImageTypes,
    if (!enableTotalRecordCount) 'enableTotalRecordCount': false,
    'genreIds': genreIds,
    'genres': genres,
    'years': years,
    'includeItemTypes': includeItemTypes,
    'excludeItemTypes': excludeItemTypes,
    'mediaTypes': mediaTypes,
    'studioIds': studioIds,
    'studios': studios,
    'tags': tags,
    'officialRatings': officialRatings,
    'nameStartsWithOrGreater': ?nameStartsWithOrGreater,
    'nameLessThan': ?nameLessThan,
  });

  /// The artist or album artist named [name], or `null` when there is
  /// none.
  ///
  /// `GET /Persons/{name}` answers any person, an actor too, and the
  /// person it answers carries no credit kind (12.4). So this reads the
  /// person, then counts the items that name them as an artist: `null` when
  /// there are none. Upper and lower case do not matter, accents do. A name
  /// with a slash, which that route cannot take, is searched for among the
  /// artists instead.
  Future<JellyfinItem?> byName({required String name}) async {
    if (!fitsInPath(name)) {
      return lookupItemByName(
        '/Persons',
        name,
        _http,
        filter: const {
          'personTypes': ['Artist', 'AlbumArtist'],
        },
      );
    }
    final check = _http.sameSession();
    final person = await _persons.byName(name: name);
    if (person == null) return null;
    check();
    // By artist alone the server also counts a name that differs in the
    // accents; by person alone, the films of an actor.
    final credits = await JellyfinItemsApi(
      _http,
    ).count(artistIds: [person.id], personIds: [person.id]);
    return credits == 0 ? null : person;
  }
}
