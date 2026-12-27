// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// Wire-contract assertions for the item-browsing and filtering surface.
///
/// Every test here inspects the query string the wrapper emits, because
/// that is the only place this defect class is observable: Jellyfin
/// silently drops an array value it cannot parse (see
/// `CommaDelimitedCollectionModelBinder`, which swallows the
/// `FormatException` and keeps going) and answers 200 with a *wider*
/// result set. Asserting on returned entities would pass either way.
///
/// The contract being pinned: an array query parameter is emitted as one
/// repeated parameter per element (`genreIds=a&genreIds=b`), never as a
/// delimited string. Jellyfin binds arrays with a comma binder on some
/// endpoints and a pipe binder on others; both take repeated values
/// verbatim without splitting, so repetition is correct for all of them.
library;

import 'dart:convert';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:test/test.dart';

import '_helpers/capturing_client.dart';

void main() {
  late CapturingAdapter adapter;
  late JellyfinClient client;

  setUp(() {
    adapter = CapturingAdapter();
    client = capturingClient(adapter);
  });

  group('JellyfinItemsApi.list id filters', () {
    test('every id list is repeated, not delimiter-joined', () async {
      await client.items.list(
        ids: const ['i1', 'i2'],
        excludeItemIds: const ['x1', 'x2'],
        genreIds: const ['g1', 'g2'],
        artistIds: const ['a1', 'a2'],
        albumArtistIds: const ['aa1', 'aa2'],
        contributingArtistIds: const ['ca1', 'ca2'],
        albumIds: const ['al1', 'al2'],
        studioIds: const ['s1', 's2'],
        personIds: const ['p1', 'p2'],
      );

      expect(adapter.path, '/Items');
      expect(adapter.query['ids'], ['i1', 'i2']);
      expect(adapter.query['excludeItemIds'], ['x1', 'x2']);
      expect(adapter.query['genreIds'], ['g1', 'g2']);
      expect(adapter.query['artistIds'], ['a1', 'a2']);
      expect(adapter.query['albumArtistIds'], ['aa1', 'aa2']);
      expect(adapter.query['contributingArtistIds'], ['ca1', 'ca2']);
      expect(adapter.query['albumIds'], ['al1', 'al2']);
      expect(adapter.query['studioIds'], ['s1', 's2']);
      expect(adapter.query['personIds'], ['p1', 'p2']);
    });

    test('no id list is joined with a comma or a pipe', () async {
      await client.items.list(
        genreIds: const ['g1', 'g2'],
        artistIds: const ['a1', 'a2'],
      );

      // `,` encodes as %2C and `|` as %7C — a joined list would leave
      // one of them between the two ids.
      expect(adapter.rawQuery, isNot(contains('%2C')));
      expect(adapter.rawQuery, isNot(contains('%7C')));
      expect(adapter.rawQuery, isNot(contains('g1,g2')));
      expect(adapter.rawQuery, isNot(contains('g1|g2')));
    });

    test('name filters travel alongside their id counterparts', () async {
      await client.items.list(
        genres: const ['Rock', 'Jazz'],
        artists: const ['Bowie'],
        albums: const ['Low'],
        studios: const ['4AD'],
        tags: const ['live', 'remaster'],
        officialRatings: const ['PG'],
        years: const [1977, 1980],
      );

      expect(adapter.query['genres'], ['Rock', 'Jazz']);
      expect(adapter.query['artists'], ['Bowie']);
      expect(adapter.query['albums'], ['Low']);
      expect(adapter.query['studios'], ['4AD']);
      expect(adapter.query['tags'], ['live', 'remaster']);
      expect(adapter.query['officialRatings'], ['PG']);
      expect(adapter.query['years'], ['1977', '1980']);
    });

    test('a name containing a delimiter survives intact', () async {
      await client.items.list(genres: const ['Rock, Pop', 'Jazz|Funk']);

      // Exactly two values, each still whole. A joined encoding would
      // make the server split these into four bogus genres.
      expect(adapter.query['genres'], ['Rock, Pop', 'Jazz|Funk']);
    });

    test('empty lists are omitted entirely', () async {
      await client.items.list(parentId: 'lib-1');

      for (final key in const [
        'ids',
        'genreIds',
        'genres',
        'artistIds',
        'albumIds',
        'studioIds',
        'personIds',
        'tags',
        'years',
        'officialRatings',
      ]) {
        expect(
          adapter.query.containsKey(key),
          isFalse,
          reason: '$key should not be sent when empty',
        );
      }
    });
  });

  group('JellyfinItemsApi.list fields and sorting', () {
    test('sends no fields param by default', () async {
      await client.items.list(parentId: 'lib-1');
      expect(adapter.query.containsKey('fields'), isFalse);
    });

    test('musicFields is opt-in and repeated', () async {
      await client.items.list(fields: JellyfinItemsApi.musicFields);
      expect(adapter.query['fields'], JellyfinItemsApi.musicFields);
    });

    test('omits sortOrder when there is no sortBy to apply it to', () async {
      await client.items.list(parentId: 'lib-1');
      expect(adapter.query.containsKey('sortBy'), isFalse);
      expect(adapter.query.containsKey('sortOrder'), isFalse);
    });

    test('multi-column sortBy is repeated and carries sortOrder', () async {
      await client.items.list(
        sortBy: const [
          JellyfinSortField.albumArtist,
          JellyfinSortField.sortName,
        ],
        descending: true,
      );
      expect(adapter.query['sortBy'], ['AlbumArtist', 'SortName']);
      expect(adapter.query['sortOrder'], ['Descending']);
    });
  });

  group('JellyfinItemsApi.count', () {
    setUp(() {
      adapter.body = jsonEncode({'Items': <dynamic>[], 'TotalRecordCount': 42});
    });

    test('counts a genre- and search-scoped set without fetching it', () async {
      final total = await client.items.count(
        parentId: 'lib-1',
        includeItemTypes: const [JellyfinItemKind.audio],
        genreIds: const ['g1', 'g2'],
        searchTerm: 'bowie',
      );

      expect(total, 42);
      expect(adapter.path, '/Items');
      expect(adapter.query['genreIds'], ['g1', 'g2']);
      expect(adapter.query['searchTerm'], ['bowie']);
      expect(adapter.query['includeItemTypes'], ['Audio']);
      expect(adapter.query['limit'], ['0']);
      expect(adapter.query['enableTotalRecordCount'], ['true']);
      expect(adapter.query['enableImages'], ['false']);
      expect(adapter.query['enableUserData'], ['false']);
    });

    test('narrows exactly like list does', () async {
      // Same narrowing arguments through both entry points must reach
      // the wire identically; if one grows a filter the other lacks,
      // callers are pushed back to the list(limit: 1) workaround.
      const narrowing = <String>[
        'parentId',
        'includeItemTypes',
        'excludeItemTypes',
        'mediaTypes',
        'searchTerm',
        'filters',
        'ids',
        'excludeItemIds',
        'genreIds',
        'genres',
        'artistIds',
        'artists',
        'albumArtistIds',
        'contributingArtistIds',
        'albumIds',
        'albums',
        'studioIds',
        'studios',
        'personIds',
        'tags',
        'officialRatings',
        'years',
        'nameStartsWith',
        'isFavorite',
        'isPlayed',
        'recursive',
      ];

      await client.items.list(
        parentId: 'lib-1',
        includeItemTypes: const [JellyfinItemKind.audio],
        excludeItemTypes: const [JellyfinItemKind.folder],
        mediaTypes: const [JellyfinMediaType.audio],
        searchTerm: 'bowie',
        filters: const [JellyfinItemFilter.isFavorite],
        ids: const ['i1'],
        excludeItemIds: const ['x1'],
        genreIds: const ['g1'],
        genres: const ['Rock'],
        artistIds: const ['a1'],
        artists: const ['Bowie'],
        albumArtistIds: const ['aa1'],
        contributingArtistIds: const ['ca1'],
        albumIds: const ['al1'],
        albums: const ['Low'],
        studioIds: const ['s1'],
        studios: const ['4AD'],
        personIds: const ['p1'],
        tags: const ['live'],
        officialRatings: const ['PG'],
        years: const [1977],
        nameStartsWith: 'B',
        isFavorite: true,
        isPlayed: false,
        recursive: false,
      );
      final fromList = adapter.query;

      await client.items.count(
        parentId: 'lib-1',
        includeItemTypes: const [JellyfinItemKind.audio],
        excludeItemTypes: const [JellyfinItemKind.folder],
        mediaTypes: const [JellyfinMediaType.audio],
        searchTerm: 'bowie',
        filters: const [JellyfinItemFilter.isFavorite],
        ids: const ['i1'],
        excludeItemIds: const ['x1'],
        genreIds: const ['g1'],
        genres: const ['Rock'],
        artistIds: const ['a1'],
        artists: const ['Bowie'],
        albumArtistIds: const ['aa1'],
        contributingArtistIds: const ['ca1'],
        albumIds: const ['al1'],
        albums: const ['Low'],
        studioIds: const ['s1'],
        studios: const ['4AD'],
        personIds: const ['p1'],
        tags: const ['live'],
        officialRatings: const ['PG'],
        years: const [1977],
        nameStartsWith: 'B',
        isFavorite: true,
        isPlayed: false,
        recursive: false,
      );
      final fromCount = adapter.query;

      for (final key in narrowing) {
        expect(fromList[key], isNotNull, reason: 'list() did not send $key');
        expect(
          fromCount[key],
          fromList[key],
          reason: 'count() and list() disagree on $key',
        );
      }
    });
  });

  group('JellyfinArtistsApi', () {
    test('list asks /Persons for the Artist kind', () async {
      await client.artists.list(parentId: 'lib', nameStartsWith: 'A');

      expect(adapter.path, '/Persons');
      expect(adapter.query['personTypes'], ['Artist']);
      expect(adapter.query['parentId'], ['lib']);
      expect(adapter.query['nameStartsWith'], ['A']);
      expect(adapter.query['startIndex'], ['0']);
    });

    test('albumArtists asks /Persons for the AlbumArtist kind', () async {
      await client.artists.albumArtists(
        fields: const [JellyfinItemField.overview],
        filters: const [JellyfinItemFilter.isFavorite],
      );

      expect(adapter.path, '/Persons');
      expect(adapter.query['personTypes'], ['AlbumArtist']);
      expect(adapter.query['fields'], ['Overview']);
      expect(adapter.query['filters'], ['IsFavorite']);
    });

    // Two people with a credit as artist, and an actor. As 12.4 does, the
    // search takes the accents off the term and not off the names.
    void servePeople() => adapter.respond = (r) {
      const people = {
        'p1': 'Queen',
        'p2': 'Città',
        'p3': 'Tom Hanks',
        'p4': 'Motorhead',
      };
      final query = r.uri.queryParameters;
      return switch (r.uri.pathSegments) {
        ['Persons'] => CannedResponse.json({
          'Items': [
            for (final MapEntry(key: id, value: name) in people.entries)
              if (id != 'p3' && name == query['searchTerm'])
                if (name != 'Città') {'Id': id, 'Name': name},
          ],
        }),
        ['Persons', final name] => switch (people.entries.where(
          (e) => e.value.toLowerCase() == name.toLowerCase(),
        )) {
          Iterable(isEmpty: true) => CannedResponse(404, const []),
          final found => CannedResponse.json({
            'Id': found.first.key,
            'Name': found.first.value,
          }),
        },
        _ => CannedResponse.json({
          'Items': <Object?>[],
          // By artist alone 12.4 also counts the artist that differs in the
          // accents: here Motörhead for the actor p4.
          'TotalRecordCount':
              query['artistIds'] == 'p3' || query['personIds'] == 'p4' ? 0 : 3,
        }),
      };
    };

    test('byName reads the person, then counts what they play on', () async {
      servePeople();
      expect((await client.artists.byName(name: 'queen'))!.id, 'p1');
      expect(adapter.requests, hasLength(2));
      expect(adapter.requests.first.uri.path, '/Persons/queen');
      expect(adapter.path, '/Items');
      expect(adapter.query['artistIds'], ['p1']);
      expect(adapter.query['personIds'], ['p1']);
      expect(adapter.query['limit'], ['0']);
    });

    test('byName finds a name with an accent', () async {
      servePeople();
      expect((await client.artists.byName(name: 'Città'))!.id, 'p2');
    });

    test('musicArtists asks /Artists, sorted and narrowed', () async {
      await client.artists.musicArtists(
        parentId: 'lib',
        sortBy: const [JellyfinSortField.sortName],
        descending: true,
        genreIds: const ['g1', 'g2'],
        isFavorite: true,
        filters: const [JellyfinItemFilter.isPlayed],
        limit: 0,
      );

      expect(adapter.path, '/Artists');
      expect(adapter.query['parentId'], ['lib']);
      expect(adapter.query['sortBy'], ['SortName']);
      expect(adapter.query['sortOrder'], ['Descending']);
      expect(adapter.query['genreIds'], ['g1', 'g2']);
      expect(adapter.query['isFavorite'], ['true']);
      expect(adapter.query['filters'], ['IsPlayed']);
      expect(adapter.query['limit'], ['0']);
      expect(adapter.query.containsKey('personTypes'), isFalse);
    });

    test('musicAlbumArtists asks /Artists/AlbumArtists', () async {
      await client.artists.musicAlbumArtists(parentId: 'lib');

      expect(adapter.path, '/Artists/AlbumArtists');
      expect(adapter.query['parentId'], ['lib']);
      expect(adapter.query.containsKey('sortOrder'), isFalse);
    });

    test('byName is null for an actor and for a name nobody has', () async {
      servePeople();
      expect(await client.artists.byName(name: 'Tom Hanks'), isNull);
      expect(await client.artists.byName(name: 'Motorhead'), isNull);
      expect(await client.artists.byName(name: 'Nobody'), isNull);
    });

    test('byName does not go on as another user', () async {
      servePeople();
      final answer = adapter.respond!;
      adapter.respond = (r) {
        client.setSession(token: 'tok-b', userId: 'user-2');
        return answer(r);
      };
      await expectLater(
        client.artists.byName(name: 'Queen'),
        throwsA(
          isA<JellyfinException>().having(
            (e) => e.type,
            'type',
            JellyfinErrorType.state,
          ),
        ),
      );
      expect(adapter.requests, hasLength(1));
    });
  });

  group('JellyfinTvShowsApi.episodes', () {
    test('sends sortBy as a single enum value', () async {
      // /Shows/{seriesId}/Episodes binds `ItemSortBy? sortBy` — one
      // enum, not a collection. A comma-joined list never parses.
      await client.tvShows.episodes(
        seriesId: 'series-1',
        sortBy: 'PremiereDate',
      );

      expect(adapter.path, '/Shows/series-1/Episodes');
      expect(adapter.query['sortBy'], ['PremiereDate']);
      expect(adapter.rawQuery, isNot(contains('%2C')));
    });

    test('omits sortBy when not given', () async {
      await client.tvShows.episodes(seriesId: 'series-1');
      expect(adapter.query.containsKey('sortBy'), isFalse);
    });
  });

  group('JellyfinLibraryApi.similarItems', () {
    test('excludeArtistIds is a repeated list', () async {
      await client.library.similarItems(
        itemId: 'item-1',
        excludeArtistIds: const ['a1', 'a2'],
      );

      expect(adapter.path, '/Items/item-1/Similar');
      expect(adapter.query['excludeArtistIds'], ['a1', 'a2']);
    });

    test('omits excludeArtistIds when empty', () async {
      await client.library.similarItems(itemId: 'item-1');
      expect(adapter.query.containsKey('excludeArtistIds'), isFalse);
    });
  });

  group('JellyfinLibraryApi.collections', () {
    test('hits /Items/{id}/Collections with paging and fields', () async {
      await client.library.collections(
        itemId: 'item-1',
        startIndex: 10,
        limit: 5,
        fields: const [
          JellyfinItemField.overview,
          JellyfinItemField.childCount,
        ],
      );

      expect(adapter.path, '/Items/item-1/Collections');
      expect(adapter.query['startIndex'], ['10']);
      expect(adapter.query['limit'], ['5']);
      expect(adapter.query['fields'], ['Overview', 'ChildCount']);
    });

    test('sends no query at all when nothing is asked', () async {
      await client.library.collections(itemId: 'item-1');
      expect(adapter.path, '/Items/item-1/Collections');
      expect(adapter.query.containsKey('startIndex'), isFalse);
      expect(adapter.query.containsKey('limit'), isFalse);
      expect(adapter.query.containsKey('fields'), isFalse);
    });
  });

  group('sibling browse endpoints use the same encoding', () {
    test('genres.list', () async {
      await client.genres.list(
        includeItemTypes: const [
          JellyfinItemKind.musicAlbum,
          JellyfinItemKind.audio,
        ],
        fields: const [JellyfinItemField.overview, JellyfinItemField.genres],
        sortBy: const [JellyfinSortField.sortName],
      );
      expect(adapter.query['includeItemTypes'], ['MusicAlbum', 'Audio']);
      expect(adapter.query['fields'], ['Overview', 'Genres']);
      expect(adapter.query['sortBy'], ['SortName']);
    });

    test('studios.list', () async {
      await client.studios.list(
        includeItemTypes: const [
          JellyfinItemKind.movie,
          JellyfinItemKind.series,
        ],
        enableImageTypes: const ['Primary', 'Thumb'],
      );
      expect(adapter.query['includeItemTypes'], ['Movie', 'Series']);
      expect(adapter.query['enableImageTypes'], ['Primary', 'Thumb']);
    });

    test('persons.list', () async {
      await client.persons.list(
        personTypes: const ['Actor', 'Director'],
        excludePersonTypes: const ['Writer'],
      );
      expect(adapter.query['personTypes'], ['Actor', 'Director']);
      expect(adapter.query['excludePersonTypes'], ['Writer']);
    });

    test('persons.list scoping and alphabet params', () async {
      await client.persons.list(
        parentId: 'lib-1',
        startIndex: 20,
        nameStartsWith: 'B',
        nameStartsWithOrGreater: 'A',
        nameLessThan: 'C',
        personTypes: const ['Artist'],
      );
      expect(adapter.path, '/Persons');
      expect(adapter.query['parentId'], ['lib-1']);
      expect(adapter.query['startIndex'], ['20']);
      expect(adapter.query['nameStartsWith'], ['B']);
      expect(adapter.query['nameStartsWithOrGreater'], ['A']);
      expect(adapter.query['nameLessThan'], ['C']);
      expect(adapter.query['personTypes'], ['Artist']);
    });

    test('persons.list omits scoping params when unset', () async {
      await client.persons.list();
      for (final k in const [
        'parentId',
        'startIndex',
        'nameStartsWith',
        'nameStartsWithOrGreater',
        'nameLessThan',
      ]) {
        expect(adapter.query.containsKey(k), isFalse, reason: k);
      }
    });

    test('years.list', () async {
      await client.years.list(
        mediaTypes: const [JellyfinMediaType.video, JellyfinMediaType.audio],
        sortBy: const [JellyfinSortField.productionYear],
      );
      expect(adapter.query['mediaTypes'], ['Video', 'Audio']);
      expect(adapter.query['sortBy'], ['ProductionYear']);
    });

    test('search.hints', () async {
      await client.search.hints(
        query: 'bowie',
        includeItemTypes: const [
          JellyfinItemKind.audio,
          JellyfinItemKind.musicAlbum,
        ],
        mediaTypes: const [JellyfinMediaType.audio],
      );
      expect(adapter.path, '/Search/Hints');
      expect(adapter.query['includeItemTypes'], ['Audio', 'MusicAlbum']);
      expect(adapter.query['mediaTypes'], ['Audio']);
    });

    test('filter.facets', () async {
      await client.filter.facets(
        includeItemTypes: const [
          JellyfinItemKind.audio,
          JellyfinItemKind.musicAlbum,
        ],
      );
      expect(adapter.path, '/Items/Filters2');
      expect(adapter.query['includeItemTypes'], ['Audio', 'MusicAlbum']);
    });

    test('suggestions.list', () async {
      await client.suggestions.list(
        mediaType: const [JellyfinMediaType.audio, JellyfinMediaType.video],
        type: const [JellyfinItemKind.musicAlbum, JellyfinItemKind.movie],
      );
      expect(adapter.path, '/Items/Suggestions');
      expect(adapter.query['mediaType'], ['Audio', 'Video']);
      expect(adapter.query['type'], ['MusicAlbum', 'Movie']);
    });

    test('userViews.list', () async {
      await client.userViews.list(presetViews: const ['music', 'movies']);
      expect(adapter.query['presetViews'], ['music', 'movies']);
    });
  });

  group('JellyfinPlaylistsApi.items', () {
    test('sends no fields param by default', () async {
      await client.playlists.items(playlistId: 'pl-1');
      expect(adapter.path, '/Playlists/pl-1/Items');
      expect(adapter.query.containsKey('fields'), isFalse);
    });

    test('musicFields is opt-in and repeated', () async {
      await client.playlists.items(
        playlistId: 'pl-1',
        fields: JellyfinItemsApi.musicFields,
      );
      expect(adapter.query['fields'], JellyfinItemsApi.musicFields);
    });
  });
}
