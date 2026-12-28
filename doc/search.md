This page covers three things that help people find and enjoy music: a search box, mixes and suggestions made by the server, and lyrics.

## Searching as the user types

A search box usually shows a few artists, a few albums and a few tracks. Ask for each kind on its own. In a single search a word that is in many titles fills the list with tracks, and hides the artist of that name:

```dart
Timer? pause;
JellyfinCancelToken? pending;

Future<void> search(String query) async {
  final token = pending = JellyfinCancelToken();
  final items = jellyfin.withCancelToken(token).items;
  try {
    final [artists, albums, tracks] = await Future.wait([
      for (final kind in const [
        JellyfinItemKind.musicArtist,
        JellyfinItemKind.musicAlbum,
        JellyfinItemKind.audio,
      ])
        items.list(
          searchTerm: query,
          includeItemTypes: [kind],
          limit: 10,
          enableTotalRecordCount: false,
        ),
    ]);
    showResults([...artists.items, ...albums.items, ...tracks.items]);
  } on JellyfinException catch (e) {
    if (!e.isCancelled) showError('The search failed');
  }
}

void onQueryChanged(String query) {
  pause?.cancel();
  pending?.cancel();
  if (query.trim().isEmpty) {
    showResults(const <JellyfinItem>[]);
  } else {
    pause = Timer(const Duration(milliseconds: 300), () => search(query));
  }
}
```

The timer waits until the user stops typing for a moment, so eight quick letters make one search and not eight. The token drops the search before it, so an old answer can never replace a newer one.

### More than the first results

The server goes on for three pages and no further. With pages of 50, a word that is in 1,000 titles gives 150 of them, then an empty page, and `totalRecordCount` says 150 too. So do not page through a search. When the user asks for more, search again with a larger `limit`, up to 1,000 for example. Without a `limit` you get 100. `items.count()` with the same `searchTerm` gives the real number.

### Short results with hints

`search.hints()` answers with short results, enough to draw a list. It looks through all the libraries, unless you pass a `parentId`:

```dart
final hints = await jellyfin.search.hints(
  query: query,
  includeItemTypes: const [
    JellyfinItemKind.musicAlbum,
    JellyfinItemKind.audio,
  ],
  limit: 30,
);
```

Each result has a `name`, a `type` that tells an album from a track, and the `itemId` to open it with. For the picture, pass `itemId` and `primaryImageTag` to `images.url()`.

There is no second page here. With `musicArtist` as the only kind the answer is always empty: use `items.list()` for artists.

`hints` looks at media and artists. If your app also shows genres, studios or people, turn them on.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/search.svg" width="100%" alt="A table of switches for search.hints(): this library turns on includeArtists and includeMedia and leaves includeGenres, includeStudios and includePeople off, while the server alone has all five on. Without a limit the server sends 100 at most"></picture>

### Searching inside a library

`items.list()` also combines the search with a library, with filters and with an order:

```dart
final albums = await jellyfin.items.list(
  parentId: music.id,
  includeItemTypes: const [JellyfinItemKind.musicAlbum],
  searchTerm: query,
  filters: const [JellyfinItemFilter.isFavorite],
  limit: 50,
);
```

The [Library](https://pub.dev/documentation/dart_jellyfin/latest/topics/Library-topic.html) guide explains the other parameters.

## Playing an instant mix

An instant mix is a list of tracks that go well with the one you start from. It is what you need for a "Start radio" button:

```dart
final mix = await jellyfin.instantMix.fromItem(itemId: track.id, limit: 50);
playQueue(mix.items);
```

`fromItem` accepts a track, an album, an artist, a playlist or a genre. The other methods do the same for one kind each, so you can use this one everywhere.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/mix.svg" width="100%" alt="Five methods of instantMix on the left, each with its route: fromSong, fromAlbum, fromArtist, fromPlaylist and fromItem, which also takes a MusicGenre. All of them lead to the same result on the right, a JellyfinQueryResult with a page of tracks"></picture>

If a mix comes back empty, look at the id. Jellyfin keeps artists and genres under two ids, and only one of them makes a mix. For an artist, take the id from the `artistItems` of a track. For a genre, take it from `genreItems`, or from `genres.list()` with the `parentId` of the music library.

The mix of an artist is built from their genres. If no track shares those genres, it is empty even when the id is right.

## Showing suggestions

```dart
final suggestions = await jellyfin.suggestions.list(
  type: const [JellyfinItemKind.musicAlbum],
  limit: 12,
);
```

The server picks the items for the user who is signed in. For films there are also rows with a reason, such as "Because you watched", in [TV, movies and live TV](https://pub.dev/documentation/dart_jellyfin/latest/topics/TV,%20movies%20and%20live%20TV-topic.html).

## Showing lyrics

```dart
final lyrics = await jellyfin.audio.lyrics(itemId: track.id);
if (lyrics == null) {
  showMessage('No lyrics for this track');
} else if (lyrics.isSynced) {
  showSyncedLyrics(lyrics.lines);
} else {
  showText(lyrics.toPlainText());
}
```

You can tell beforehand whether it is worth asking: `track.hasLyrics` is true when the server has them.

Synced lyrics have a time on each line. To highlight the one being sung, look for the last line that has already started:

```dart
int currentLine(List<JellyfinLyricLine> lines, Duration position) =>
    lines.lastIndexWhere((line) {
      final start = line.start;
      return start != null && start <= position;
    });
```

The result is -1 before the first line. Some lyrics have a time for each word too. In that case `lyrics.hasCues` is true, and each line has its words in `cues`.

### Saving them to a file

LRC is the usual format for synced lyrics, and many players read it. The server does not hand out the original file, but you can write one again:

```dart
await File('track.lrc').writeAsString(lyrics.toLrc(enhanced: lyrics.hasCues));
```

With `enhanced: true` the words keep their times as well. Some players do not understand that form, so leave it out if the file is for others.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/lyrics.svg" width="100%" alt="A waveform from 12.00 to 13.10 s with Hello until 12.40 and world after it, and the whole line below. The same line written by toLrc(enhanced: true) with a time per word, by toLrc() with one per line, and by toPlainText() with none"></picture>

## Adding lyrics to the server

These calls change what every user sees, so they need a user with permission to manage lyrics.

If you have a file, upload it:

```dart
final uploaded = await jellyfin.lyrics.upload(
  itemId: track.id,
  fileName: 'track.lrc',
  body: await File('track.lrc').readAsBytes(),
);
```

The server reads the format from the end of `fileName`. Show the lyrics that `upload` returns, because reading them again straight away may still answer that there are none.

If the server has a plugin that finds lyrics, you can search with it and attach the result that the user picks:

```dart
final found = await jellyfin.lyrics.searchRemote(itemId: track.id);

if (found.isNotEmpty) {
  await jellyfin.lyrics.downloadRemote(
    itemId: track.id,
    lyricId: found.first.id,
  );
}
```

`lyrics.previewRemote()` reads a result without attaching it, and `lyrics.delete()` removes the lyrics of a track.
