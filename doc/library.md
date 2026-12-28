This page shows how to read what is on the server: the libraries of a user, the albums, tracks and artists in them, and the filters and home rows that a music or video app needs. Nearly everything goes through one call, `items.list()`, so start there. The last sections cover collections and channels, which few apps use.

## Finding the libraries

A Jellyfin server holds several libraries, for example one for music and one for films. Ask for the ones that the user can see:

```dart
final libraries = await jellyfin.library.userViews();
final music = libraries.where((library) => library.isMusic).firstOrNull;
if (music == null) {
  showMessage('There is no music library on this server');
  return;
}
```

Keep `music.id`. You pass it as `parentId` in most of the calls on this page, to stay inside that library. Without it, you get results from all of them.

A user can have more than one music library, so a real app should let them choose. `library.collectionType` tells you the kind of the others, and there are `isMovies`, `isTvShows` and `isPhotos` for the common ones.

## Listing albums

```dart
final page = await jellyfin.items.list(
  parentId: music.id,
  includeItemTypes: const [JellyfinItemKind.musicAlbum],
  sortBy: const [JellyfinSortField.sortName],
  fields: JellyfinItemsApi.browseFields,
  limit: 50,
);

for (final album in page.items) {
  print('${album.name} by ${album.albumArtist}');
}
print('${page.totalRecordCount} albums in all');
```

`includeItemTypes` says what you are looking for. Albums, tracks, films, series and playlists are all items, and all of them arrive as a `JellyfinItem`. Change the kind and the same call lists something else.

### Choosing how much to ask for

The server leaves out many details unless you name them in `fields`. Two ready-made lists cover most screens:

- `JellyfinItemsApi.browseFields` is for grids and lists. It adds genres, the date added and the number of tracks.
- `JellyfinItemsApi.musicFields` is for a queue or a screen with the details of a track. It adds the files behind each track, with their format and bitrate.

Use the second one only where you show those details, because it makes the answer much larger. For films it weighs even more: 100 films took 1.5 MB with `musicFields` and 68 KB with `browseFields`.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/library.svg" width="100%" alt="items.list takes 37 item kinds, 9 filters, 30 sort keys, a page and 49 fields, and gives a JellyfinQueryResult with items, totalRecordCount and startIndex. Bars show the JSON of one track: 3.2 KB with musicFields, 1.2 KB with browseFields"></picture>

If a property of an item is empty when you expected a value, it probably needs a field. The [JellyfinItem](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinItem-class.html) reference says which one.

### Loading the next page

A library can have thousands of albums, so load them a page at a time. To get the next page, repeat the call with `startIndex`, the number of items to skip:

```dart
final next = await jellyfin.items.list(
  parentId: music.id,
  includeItemTypes: const [JellyfinItemKind.musicAlbum],
  sortBy: const [JellyfinSortField.sortName],
  startIndex: albums.length,
  limit: 50,
  enableTotalRecordCount: false, // the total is known already
);
```

To go through a whole library, for example to fill a local database, use `JellyfinPaging`, which asks for the pages by itself. [Errors and paging](https://pub.dev/documentation/dart_jellyfin/latest/topics/Errors%20and%20paging-topic.html) shows how.

### Showing the cover

```dart
final coverId = album.artworkItemId;
final cover = coverId == null
    ? null
    : jellyfin.images.url(
        itemId: coverId,
        tag: album.artworkVersion,
        maxWidth: 512,
        maxHeight: 512,
      );
```

This works for tracks too: one without a picture of its own gives you the cover of its album. [User data and images](https://pub.dev/documentation/dart_jellyfin/latest/topics/User%20data%20and%20images-topic.html) has more about sizes and formats.

## Listing the tracks of an album

```dart
final tracks = await jellyfin.items.list(
  albumIds: [album.id],
  includeItemTypes: const [JellyfinItemKind.audio],
  sortBy: const [
    JellyfinSortField.parentIndexNumber, // the disc
    JellyfinSortField.indexNumber, // the track
  ],
  fields: JellyfinItemsApi.musicFields,
);

for (final track in tracks.items) {
  print('${track.indexNumber}. ${track.name}');
}
```

To play one, turn its id into a URL as [Audio streaming and HLS](https://pub.dev/documentation/dart_jellyfin/latest/topics/Audio%20streaming%20and%20HLS-topic.html) explains.

If you only have an id, for example from a saved queue, `items.byId()` reads that one item with all its details. It returns `null` if the item is no longer on the server.

For a whole queue, `items.byIds()` reads any number of items and keeps your order:

```dart
final queue = await jellyfin.items.byIds(itemIds: savedIds);
```

An item that is gone, or that the user may not see, is left out, so the answer can be shorter than your list. Do not pass a list of ids that may be empty to `items.list(ids: ...)`: with no ids it returns the whole library.

## Listing artists

```dart
final artists = await jellyfin.artists.albumArtists(
  parentId: music.id,
  limit: 100,
);
```

This gives the artists who have at least one album, which is what an Artists tab usually shows. `artists.list()` also includes those who only appear on a single track. Both answer in order of name, and `nameStartsWith: 'B'` jumps to a letter.

For a search box use `artists.musicArtists(searchTerm: ...)`, which the next section describes. With `searchTerm`, `artists.list()` and `albumArtists()` do not find names such as Björk or Кино, because of the accent and the alphabet. The same goes for the letters: `musicArtists()` puts Åbo under A, while `artists.list()` finds it under no letter.

To find one artist by the exact name, use `artists.byName(name: 'Björk')`. It returns `null` if nobody has that name, or if the person is only an actor.

When the user opens an artist, use the id to list their music:

```dart
final albums = await jellyfin.items.list(
  parentId: music.id,
  includeItemTypes: const [JellyfinItemKind.musicAlbum],
  albumArtistIds: [artist.id],
  sortBy: const [JellyfinSortField.productionYear],
  descending: true,
);
```

For the tracks, ask for `JellyfinItemKind.audio` and pass `artistIds` instead.

### An artist has two ids

Jellyfin 12 keeps each artist twice: as a person, like an actor or a director, and as a music artist. The calls above answer with the person. That id is right for listing music, but an instant mix made from it is empty, and a favourite set on one of the two does not show on the other.

If your app has mixes or favourite artists, use the music artist everywhere. You find its id in the `artistItems` and `albumArtistItems` of a track, or you can list them:

```dart
final favourites = await jellyfin.artists.musicArtists(
  parentId: music.id,
  sortBy: const [JellyfinSortField.sortName],
  isFavorite: true,
);
```

`musicAlbumArtists()` does the same for artists with an album. These two calls can also sort, and filter by genre and year, so for a music app they are the better choice.

Genres have the same trap. `genres.list()` gives the ids that work everywhere only if you pass the `parentId` of the music library.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/ids.svg" width="100%" alt="A table of four pairs of calls. artists.list gives a Person id and genres.list a Genre id: both filter items.list, neither seeds a mix. artists.musicArtists gives a MusicArtist id and genres.list with parentId a MusicGenre id: both do both"></picture>

To list the artists of one library, do not use `items.list()`. It ignores `parentId` for them and answers with those of every library.

## Filtering and sorting

`items.list()` has a parameter for each thing you can filter by, and you can combine them:

```dart
final result = await jellyfin.items.list(
  parentId: music.id,
  includeItemTypes: const [JellyfinItemKind.musicAlbum],
  genreIds: [genre.id],
  years: const [1996, 1997],
  filters: const [JellyfinItemFilter.isFavorite],
  sortBy: const [JellyfinSortField.random],
  limit: 50,
);
```

Where there is a choice between ids and names, such as `genreIds` and `genres`, prefer the ids, because they stay the same when someone corrects a name. The [list](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinItemsApi/list.html) reference has all the parameters.

The less common filters are together in `JellyfinItemCriteria`, for `items.list()` and `items.count()`. These are the 4K films with Italian audio that came out from 2020 on:

```dart
final result = await jellyfin.items.list(
  parentId: movies.id,
  recursive: true,
  includeItemTypes: const [JellyfinItemKind.movie],
  criteria: JellyfinItemCriteria(
    is4K: true,
    audioLanguages: const ['ita'],
    minPremiereDate: DateTime.utc(2020),
  ),
);
```

The [JellyfinItemCriteria](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinItemCriteria-class.html) reference lists them all.

A random order is a new one at every request, so ask for a single page. If you went on with `startIndex`, some items would come twice and others never.

If you only need the number, for example to write "12 albums" on a button, `items.count()` takes the same filters and does not download the items.

### Offering only the filters that exist

Before you draw a row of filter chips, ask the server which genres and tags the library really has:

```dart
final facets = await jellyfin.filter.facets(
  parentId: music.id,
  includeItemTypes: const [JellyfinItemKind.musicAlbum],
);

for (final genre in facets.genres) {
  addChip(genre.name, genreId: genre.id);
}
```

`filter.legacy()` is an older call that you still need for the years and the age ratings. It gives the genres by name only.

### Genres on a page of their own

```dart
final genres = await jellyfin.genres.list(
  parentId: music.id,
  sortBy: const [JellyfinSortField.sortName],
);
```

The answer contains items, so you can show a picture for each. To find one genre by its name, use `genres.musicGenre(name: 'Ambient', parentId: music.id)`.

## Filling a home screen

```dart
final recentlyAdded = await jellyfin.items.latest(
  parentId: music.id,
  includeItemTypes: const [JellyfinItemKind.musicAlbum],
  limit: 12,
);

final resume = await jellyfin.items.resume(
  mediaTypes: const [JellyfinMediaType.video],
  limit: 12,
);

final similar = await jellyfin.library.similarAlbums(
  itemId: album.id,
  limit: 12,
);
```

`latest()` returns the newest items. `resume()` returns what the user has left halfway, for a "Continue watching" row, or "Continue listening" with audiobooks. `similarAlbums()` suits the bottom of an album page, and there are versions for artists, films and series.

[Search and lyrics](https://pub.dev/documentation/dart_jellyfin/latest/topics/Search%20and%20lyrics-topic.html) covers suggestions and instant mixes, which can fill other rows.

## People, studios and years

In a video app, the cast of a film is a list of people:

```dart
final cast = await jellyfin.persons.list(
  appearsInItemId: movie.id,
  personTypes: const ['Actor'],
);

final films = await jellyfin.items.list(
  includeItemTypes: const [JellyfinItemKind.movie],
  personIds: [cast.items.first.id],
);
```

`studios` and `years` work in the same way. Each has a `list()`, and a call to look one up: `studios.byName()` and `years.byYear()`.

Do not use those two to find out whether something exists, because the server creates the entry when it is missing. Ask in a way that only reads:

```dart
final studios = await jellyfin.studios.list(searchTerm: 'Ghibli');
final from1997 = await jellyfin.items.count(years: const [1997]);
```

## Collections

A collection groups items by hand, such as the films of a saga. To list them, call `items.list()` with `JellyfinItemKind.boxSet`. To make and change one:

```dart
final collection = await jellyfin.collection.create(
  name: 'Best of 2026',
  ids: [firstAlbum.id, secondAlbum.id],
);

await jellyfin.collection.addItems(
  collectionId: collection.id,
  ids: [thirdAlbum.id],
);
await jellyfin.collection.removeItems(
  collectionId: collection.id,
  ids: [firstAlbum.id],
);
```

The server lets a user do this only if they have permission to manage collections. Removing an item takes it out of the collection and leaves it in the library.

Both calls take any number of ids and send them in groups of 100. If a group fails, the call throws and the groups before it stay done. `library.deleteItems()`, which deletes from the server, works in the same way.

`library.collections(itemId: album.id)` goes the other way, and tells you which collections an item is in.

## Channels from plugins

Plugins can add sources such as podcasts or online radio, which Jellyfin calls channels. TV channels are something else, and are in [TV, movies and live TV](https://pub.dev/documentation/dart_jellyfin/latest/topics/TV,%20movies%20and%20live%20TV-topic.html).

```dart
final channels = await jellyfin.channels.list();

final episodes = await jellyfin.channels.items(
  channelId: channels.items.first.id,
  limit: 50,
);
```

A channel can contain folders. Pass the id of one as `folderId` to open it. `channels.latest()` lists what is new in all of them, and `channels.features()` tells what a channel supports.
