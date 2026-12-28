This page covers what the server remembers for each user, such as favourites and played marks, and the pictures of your library. The last section explains how to keep the settings of your own app on the server.

## Favourites

```dart
await jellyfin.userData.setFavorite(itemId: track.id, isFavorite: true);
```

Any item can be a favourite: a track, an album, a playlist, a film. Items that you list already say so in `item.isFavorite`, so you do not need another call to draw the heart.

Artists need some care, because Jellyfin keeps each of them under two ids with separate favourites. The [Library](https://pub.dev/documentation/dart_jellyfin/latest/topics/Library-topic.html) guide explains which one to use.

### Changing the heart at once

The answer takes a moment to arrive. To react to the tap without waiting, show the change first and take it back if the call fails:

```dart
Future<void> toggleFavourite(JellyfinItem track) async {
  final before = track.userData ??
      const JellyfinUserData(playCount: 0, isFavorite: false, played: false);
  final wanted = !before.isFavorite;

  show(track.withUserData(before.copyWith(isFavorite: wanted)));
  try {
    final saved = await jellyfin.userData.setFavorite(
      itemId: track.id,
      isFavorite: wanted,
    );
    show(track.withUserData(saved));
  } on JellyfinException {
    show(track);
  }
}
```

## Played marks and likes

```dart
await jellyfin.userData.markPlayed(itemId: episode.id);
await jellyfin.userData.markUnplayed(itemId: episode.id);

await jellyfin.userData.rate(itemId: track.id, likes: true);
await jellyfin.userData.clearRating(itemId: track.id);
```

You need `markPlayed` for a menu item, not while something plays. For that, send reports as in [Playback negotiation and reporting](https://pub.dev/documentation/dart_jellyfin/latest/topics/Playback%20negotiation%20and%20reporting-topic.html), and the server updates the record itself.

If the user played something while offline, pass the time with `datePlayed`:

```dart
await jellyfin.userData.markPlayed(itemId: track.id, datePlayed: playedAt);
```

With a date, each call adds one play and sets the date of the last play, even to an earlier one. So send the plays from the oldest to the newest, one call for each, and do not repeat a call that may have arrived. Without a date, the count becomes 1 if it was 0 and otherwise stays the same.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/userdata.svg" width="100%" alt="Four calls and what they write: markFavorite writes isFavorite, markPlayed writes played and lastPlayedDate, rate writes likes, update writes any of the fields, rating included; the first three have an undo. Each returns JellyfinUserData, whose fields are listed"></picture>

### Changing the resume position

`update` writes the values you name and leaves the others as they are. This one makes a film start from the beginning again:

```dart
await jellyfin.userData.update(itemId: movie.id, position: Duration.zero);
```

You can also set the play count, the favourite, the played mark, the like, the rating and the date of the last play, several at once if you like. A value of `null` changes nothing, so to remove a rating use `clearRating`.

The server keeps the like and the rating in step. A like alone sets the rating to 10, and a dislike to 1.

All these calls act for the user who is signed in. An administrator can act for someone else by passing a `userId`.

## Showing covers

```dart
final coverId = track.artworkItemId;
final cover = coverId == null
    ? null
    : jellyfin.images.url(
        itemId: coverId,
        tag: track.artworkVersion,
        maxWidth: 512,
        maxHeight: 512,
        quality: 85,
      );
```

The method only builds a URL, which you can give to any image widget. The server does not ask for a token to show a picture, so there is none in it.

`artworkItemId` is the item that owns the cover: the track itself, or its album when the track has no picture. It is `null` when there is none at all. `artworkVersion` changes when somebody replaces the cover. With it in the URL, your image cache never shows an old one.

### Size and format

Ask for the size at which you show the picture, in real pixels, and let the server do the work. There are three ways to say it:

| Parameters | What you get |
| :--- | :--- |
| `maxWidth`, `maxHeight` | The whole picture, inside those limits. The right choice for covers |
| `fillWidth`, `fillHeight` | A picture large enough to cover the box, for you to crop |
| `width`, `height` | Exactly that size, stretched if the shape is different |

Setting `quality` makes the file much smaller, and 85 is a good value for covers. The server sends WebP to widgets that ask for it, and JPEG to the others. To choose yourself, pass for example `format: JellyfinImagesApi.formatWebp`.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/images.svg" width="100%" alt="A 1200 by 800 cover to scale: maxWidth and maxHeight 512 give 512 by 341, fillWidth and fillHeight 512 give 768 by 512, width and height 300 stretch it. Bars of bytes: 22 KB against 9.8 at quality 85, and 53.6 and 46 against 13.4 at quality 80"></picture>

### Downloading the picture yourself

To keep covers in your own cache, or to pass one to the lock screen, fetch the bytes:

```dart
final bytes = await jellyfin.images.fetch(
  itemId: coverId,
  tag: track.artworkVersion,
  maxWidth: 512,
  maxHeight: 512,
  format: JellyfinImagesApi.formatJpg,
  cancelToken: token,
);
```

The result is `null` when the item has no picture, and the call throws when the server cannot be reached, so you know whether to try again. Cancel the token when the cover scrolls off the screen.

### Other pictures

`type` chooses another kind of picture. A film usually has a wide background, for example:

```dart
final background = jellyfin.images.url(
  itemId: movie.id,
  type: JellyfinImagesApi.typeBackdrop,
  tag: movie.backdropImageTags.firstOrNull,
  maxWidth: 1920,
);
```

If you know only a name, `artistImageUrl(artistName: 'Aphex Twin')` finds the picture of an artist, and there are similar methods for genres, studios and people. `userImageUrl()` is the picture of the user, and `uploadUserImage()` changes it.

The [JellyfinImagesApi](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinImagesApi-class.html) reference lists the other types, the effects such as blur, and the calls with which an administrator edits the pictures of an item.

## Keeping settings on the server

Display preferences are a small set of settings that the server stores for each user. If you save the settings of your app there, the user finds them on every device.

```dart
final prefs = await jellyfin.displayPreferences.get(
  displayPreferencesId: 'usersettings',
  client: 'my_app',
);

await jellyfin.displayPreferences.update(
  displayPreferencesId: 'usersettings',
  client: 'my_app',
  preferences: prefs.copyWith(
    sortBy: 'DateCreated',
    customPrefs: {...prefs.customPrefs, 'home.layout': 'compact'},
  ),
);
```

`client` keeps your settings apart from those of other apps, so always use the same name. `displayPreferencesId` is the name of one set. You can use the id of a library, for instance, to remember how the user sorts that library.

`customPrefs` is yours to fill with any text. The server stores it without reading it.

`update` replaces the whole set. Always start from what `get` returns, as above, or the settings you do not mention are lost.
