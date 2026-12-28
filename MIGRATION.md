# Migrating to 0.6.0

Your code keeps building, unless a test has a class that implements one of the sub-APIs, such as `JellyfinItemsApi`. Many of them have new methods, and many methods have new optional parameters. Add those that the analyzer lists. A class that has `noSuchMethod` needs only the parameters.

`playback.progress()` now says that the user can seek. If the item cannot be moved, such as a live radio, pass `canSeek: false`.

# Migrating to 0.5.3

Your code keeps building. `audio.universalStreamUrl()` now lets an M4A with AAC and a WAV reach the player as they are. If your player cannot open them, pass the list it had before:

```dart
final url = jellyfin.audio.universalStreamUrl(
  itemId: track.id,
  containers: ['mp3', 'aac', 'flac', 'ogg', 'opus'],
);
```

If your app connects to a URL with a user name and a password, write a `/`, `?`, `#` or `@` of the password as `%2F`, `%3F`, `%23` or `%40`. The client now refuses such a URL, where it used to call the wrong address.

# Migrating to 0.5.2

Your code keeps building, unless a test has a class that implements one of the sub-APIs. Add the new members there: `byIds()` to `items`, and `closeCode` and `closeReason` to `notifications`. Three methods have new parameters: `playback.start()`, `userData.update()` and `images.userImageUrl()`. The analyzer lists them.

# Migrating to 0.5.0

You need to change your code if it reads `raw`, or if it still calls a method that 0.4 marked as deprecated. The analyzer points out both.

## Turn on raw if you use it

Every model had a `raw` map with the whole JSON the server sent. It took most of the memory of a large library, so it is now `null` unless you ask for it. First see if the value you need has a field of its own. If it does not, turn `raw` on when your app starts:

```dart
JellyfinClient.keepRaw = true;
```

Then allow for `null` where you read it:

```dart
item.raw['CustomRating']  // before
item.raw?['CustomRating'] // after
```

Some fields that people read from `raw` now have a name of their own: `localAddress` and `startupWizardCompleted` on `JellyfinSystemInfo`, and `requiresOpening`, `openToken` and `liveStreamId` on `JellyfinMediaSource`.

The events, and a few models that you edit and send back to the server, keep `raw` in any case.

## Replace the methods that are gone

| Before | Now |
| :--- | :--- |
| `jellyfin.lyrics.forItem(itemId: id)` | `jellyfin.audio.lyrics(itemId: id)` |
| `jellyfin.liveTv.discoverTunersAlt()` | `jellyfin.liveTv.discoverTuners()` |

## What behaves differently

When two parts of your app ask for the same thing at the same time, the client sends one request and gives both the answer. You will only notice in tests that count requests. To send each one:

```dart
JellyfinClient(credentials: credentials, coalesceGets: false);
```

# Migrating to 0.4.2

Your code keeps building, unless a test has a class that implements `JellyfinNotificationsApi`. You need to act if your app catches the errors of a missing item or a missing user, or if it sends the token to other servers.

## Check for null instead of catching notFound

`items.byId()` has always answered `null` for an id that the server does not know. Now the other calls that read one thing do the same: `playlists.byId()`, `liveTv.channel()`, `recording()` and `program()`, `scheduledTasks.byId()`, `devices.info()`, `syncPlay.group()` and `lyrics.previewRemote()`.

```dart
// before
try {
  show(await jellyfin.playlists.byId(playlistId: id));
} on JellyfinException catch (error) {
  if (error.isNotFound) showMessage('This playlist is gone');
}

// after
final playlist = await jellyfin.playlists.byId(playlistId: id);
if (playlist == null) showMessage('This playlist is gone');
```

## Check that the user is signed in

Without a user, calls such as `items.list()`, `library.userViews()` and `playlists.create()` threw a `state` error. Now the server uses the owner of the token, and answers with an `auth` error if there is no token. If you relied on the old error, check `jellyfin.isAuthenticated` first.

## Send the token to other servers yourself

The token goes only to the server you are connected to. If you request a full URL on another host and it needs the token, add the header:

```dart
await jellyfin.request<Uint8List>(
  'https://other.example.com/file',
  absoluteUrl: true,
  responseType: JellyfinResponseType.bytes,
  extraHeaders: {'Authorization': myHeader},
);
```

## What behaves differently

- **Errors come sooner.** `items.downloadUrl()`, `items.fileUrl()`, `plugins.imageUrl()` and `videos.attachmentUrl()` throw a `state` error before you are connected, instead of giving a URL that cannot work. `connect()` does the same for a URL without `http://` or `https://`.
- **Answers without an id or a token are errors.** This concerns `playlists.create()`, `user.create()`, `user.currentUser()` and Quick Connect.
- **`notifications.connect()` gives up after 15 seconds.** Set `connectTimeout` for a slower server. A second `connect()` while the first is still opening throws a `state` error.
- **`userData.update()` without data changes nothing.** To clear the favourite and the played mark, call `unmarkFavorite()` and `markUnplayed()`.
- **`search.hints()` uses the signed-in user**, so it searches that user's libraries.
- **`JellyfinClient.close()` also closes the notifications.**
- **Error messages show `REDACTED`** in place of the token of a signed URL.
- **Names in a URL are encoded for you.** Do not encode a font, a language or a plugin version before you pass it.

If your tests have a class that implements `JellyfinNotificationsApi`, add `connectTimeout` to its `connect()`.

# Migrating to 0.4.0

You need Dart 3.10 and a Jellyfin server from 12.0 on. You need to change your code if it lists artists, reads answers that were maps, or uses something that 0.3 marked as deprecated. The analyzer points out most of it, but not that artists have new ids.

## Replace what is gone

| Before | Now |
| :--- | :--- |
| `musicGenres.list(parentId: id)` | `genres.list(parentId: id)` |
| `musicGenres.byName(name: name)` | `genres.musicGenre(name: name, parentId: id)` |
| `trailers.list()` | `items.list(includeItemTypes: [JellyfinItemKind.trailer])` |
| `tmdb.clientConfiguration()` | `request('/Tmdb/ClientConfiguration')`, while the server still has it |
| `instantMix.fromMusicGenre()`, `fromMusicGenreById()` | `instantMix.fromItem(itemId: genreId)` |
| `instantMix.fromArtistByName()` | `instantMix.fromArtist(artistId: artistId)` |
| `startup.configuration()` | `configuration.get()` |
| `startup.updateInitialConfiguration()` | `configuration.update()` |
| `startup.setRemoteAccess()` | `configuration.updateNamed(key: 'network', ...)` |
| `startup.firstUserAlt()` | `startup.firstUser()` |
| `liveTv.recordingGroups()` | `liveTv.recordingFolders()` |
| `liveTv.recordingsSeries()` | `liveTv.recordings()` |
| `hls.stopEncoding()` | `playback.stopped()` |
| `audio.lyricsRaw(itemId: id)` | `(await audio.lyrics(itemId: id))?.toLrc(enhanced: true)` |
| `error.isRetriable` | `error.isNetworkFailure`, or `error.isTransient` to include a busy server |
| `user.hasPassword`, `hasConfiguredPassword`, `hasConfiguredEasyPassword` | Nothing: Jellyfin 12 no longer fills them |

During the setup wizard of a server, use `request('/Startup/Configuration', method: 'POST', data: ...)` in place of the `startup` methods.

These parameters are gone too. The server ignored most of them:

| Before | Now |
| :--- | :--- |
| `liveTv.channels(searchTerm:)` | Filter the list by name |
| `tvShows.nextUp(disableFirstEpisode:)` | Leave it out |
| `maxStreamingBitrate:` in `videos.streamUrl()` and the video URLs of `hls` | `videoBitRate:` and `audioBitRate:` |
| `subtitles.streamWithTicksUrl(segmentLength:)` | `endPositionTicks:` |
| `playMethod: 'Transcode'` | `method: JellyfinPlayMethod.transcode` |
| `playbackOrder: 'Shuffle'` | `order: JellyfinPlaybackOrder.shuffle` |
| `repeatMode: 'RepeatAll'` | `repeat: JellyfinRepeatMode.all` |

## Check where you list artists

Jellyfin 12 stores artists as people, so `artists.list()`, `albumArtists()` and `byName()` now return items of the type `Person`, with ids of their own. You can filter `items.list()` with these ids. But they give an empty instant mix, they have no MusicBrainz id, and they do not carry the favourites marked before.

The two lists also lost `sortBy`, `descending`, `genres`, `genreIds`, `tags`, `officialRatings`, `years`, `mediaTypes`, `minCommunityRating`, `includeItemTypes` and `excludeItemTypes`.

If you need any of this, use `musicArtists()`, added in 0.4.1. It returns the same artists as before, with their old ids:

```dart
final artists = await jellyfin.artists.musicArtists(
  parentId: musicLibraryId,
  sortBy: const [JellyfinSortField.sortName],
);
final favourites = await jellyfin.artists.musicArtists(isFavorite: true);
```

Artist ids that your app has stored are of this kind, and keep working with `items.list()` and `instantMix`.

## Read models instead of maps

67 methods that returned maps now return models: those for live TV, plugins, packages, backups, storage, logs, localization, server configuration, remote images and subtitles, and accounts. Replace the key with the field:

```dart
final name = plugins.first['Name']; // before
final name = plugins.first.name;    // after
```

For a value without a field, read `raw`. From 0.5.0 you have to turn it on. A few methods need more:

| Method | What it returns now |
| :--- | :--- |
| `liveTv.timers()`, `seriesTimers()`, `videos.additionalParts()` | A `JellyfinQueryResult`: go through its `.items` |
| `itemLookup.searchMovies()` and the other searches | Models: pass `result.raw` to `applySearchResult()` |
| `subtitles.getRemote()` | The text of the subtitles |
| `playlists.userAccess()` | A model, or `null` |

`configuration.getNamed()`, `plugins.configuration()` and `liveTv.schedulesDirectCountries()` still return maps.

## Add cases for the new events

`JellyfinEvent` is sealed and has 11 new events, for SyncPlay, users, plugins, timers, server restarts and the activity log. A `switch` over it needs a case for each, or a `_` case. They used to arrive as `JellyfinUnknownEvent`, so replace the code that looked for them by name:

```dart
case JellyfinUnknownEvent(messageType: 'UserUpdated'): // before
case JellyfinUserUpdatedEvent():                       // after
```

## What behaves differently

- An answer of the wrong shape throws a `parse` error, and so does `collection.create()` without an id.
- `images.url()` throws an `ArgumentError` for a `percentPlayed` that is not finite.

If your tests have a class that implements one of the sub-APIs, add the new members: `musicGenre()` to `genres`, `pathUrl()` to `images`, `startActivityLog()` and `stopActivityLog()` to `notifications`.

# Migrating to 0.3.0

Every app has something to change: ids are now named parameters, and lists take types instead of strings. The analyzer points out all of it.

## Replace Dio

The package now uses `package:http`. If you never passed a `Dio` and never caught its errors, go on to the next section.

| Before | Now |
| :--- | :--- |
| `JellyfinClient(dio: myDio)` | `JellyfinClient(httpClient: myClient)` |
| `Response<T>`, `ResponseType`, `CancelToken` | `JellyfinResponse<T>`, `JellyfinResponseType`, `JellyfinCancelToken` |
| `on DioException`, `JellyfinException.fromDio` | `on JellyfinException` |
| `jellyfin.fetchBytes(url)` | `jellyfin.requestBytes(url)` |

In tests, pass a `MockClient` from `package:http/testing.dart` where you had an `HttpClientAdapter`.

## Name every id

| Before | Now |
| :--- | :--- |
| `items.byId(id)` | `items.byId(itemId: id)` |
| `playlists.delete(id)` | `playlists.delete(playlistId: id)` |
| `userData.markFavorite(id)` | `userData.markFavorite(itemId: id)` |
| `userData.setFavorite(id, true)` | `userData.setFavorite(itemId: id, isFavorite: true)` |
| `musicGenres.byName('Rock')` | `musicGenres.byName(name: 'Rock')`, gone in 0.4.0 |
| `lyrics.forItem(id)` | `audio.lyrics(itemId: id)` |

The same goes for every other method. Only a request body on its own stays without a name.

## Use types instead of strings

The server answers a misspelled value with a wrong list and no error, so these values now have types:

| Before | Now |
| :--- | :--- |
| `includeItemTypes: ['MusicAlbum']` | `includeItemTypes: [JellyfinItemKind.musicAlbum]` |
| `fields: ['Genres']` | `fields: [JellyfinItemField.genres]` |
| `sortBy: ['SortName']` | `sortBy: [JellyfinSortField.sortName]` |
| `mediaTypes: ['Audio']` | `mediaTypes: [JellyfinMediaType.audio]` |
| `filters: ['IsFavorite']` | `filters: [JellyfinItemFilter.isFavorite]` |

For a value that is not in the list, write `JellyfinItemKind('Kind')`. The ids of playlist entries have a type as well: turn a stored one into `JellyfinPlaylistEntryId(id)`.

## Read models instead of maps

| Before | Now |
| :--- | :--- |
| `(await library.counts())['SongCount']` | `(await library.counts()).songCount` |
| `item.raw['PlaylistItemId']` | `item.playlistItemId` |
| `item.raw['People']` | `item.people` |
| `item.raw['RecursiveItemCount']`, `item.raw['AlbumCount']` | `item.recursiveItemCount`, `item.albumCount` |

Some methods of `system`, `scheduledTasks`, `devices`, `activityLog`, `images`, `lyrics`, `syncPlay` and `playlists` return models in the same way. `activityLog.entries()` gives a `JellyfinQueryResult`, and `scheduledTasks.byId()`, `devices.info()` and `syncPlay.group()` give `null` for an unknown id.

The maps that are left hold `Object?` instead of `dynamic`, so a nested value needs a cast: `(raw['a'] as Map<String, Object?>)['b']`.

## Replace URLs that you built by hand

| Before | Now |
| :--- | :--- |
| `/Audio/{id}/stream?audioCodec=...` | `audio.transcodedStreamUrl()` |
| `/Audio/{id}/main.m3u8?...` | `hls.audioVariantUrl()` |
| `/Items/{id}/Images/Primary?maxWidth=...` | `images.url()` or `images.fetch()` |

For a genre that you use in an instant mix, call `genres.list()` with the `parentId` of the music library. Without it, the mix is empty.

## What behaves differently

- **An answer of the wrong shape throws** a `parse` error, instead of giving an empty list.
- **Changes to a playlist may wait.** `playlists.rename()`, `update()` and `delete()` leave a second after a change to the entries, because the server would lose them.
- **`images.url(backgroundColor:)` throws** an `ArgumentError` for a value that is not a hex colour.
- **`request()` gives `null` for an empty answer**, instead of an empty string.
- **Models are `final`.** Create them with `fromJson` instead of extending them.

If your tests have a class that implements `JellyfinClient` or one of the sub-APIs, add the new members.

`isRetriable`, `musicGenres.list()`, `audio.lyricsRaw()` and the playback parameters that take strings still work in 0.3 and are gone in 0.4.0. The chapter above has their replacements.
