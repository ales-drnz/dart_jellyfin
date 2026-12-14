# Migrating to 0.5.0

0.5.0 has three changes that can break code written for 0.4.4: the
`raw` map is off by default, the members deprecated in 0.4 are
gone, and concurrent identical GETs share one request.

## The `raw` map

Every model's `raw` is now `Map<String, Object?>?`, and it is `null`
unless you turn it on. A page of `JellyfinItem` kept the whole decoded body
beside its typed fields; 50 held pages of 1000 tracks now take about a thirteenth
of the memory.

Code that reads `raw` stops compiling. If it reads a field the models
type, use the typed field. Otherwise turn the map on, once, before the
requests whose models need it:

```dart
JellyfinClient.keepRaw = true;
```

| 0.4.4 | 0.5.0 |
| --- | --- |
| `item.raw['Field']` | `item.raw?['Field']`, with `JellyfinClient.keepRaw = true` |
| `expect(model.raw, …)` in a test | set `JellyfinClient.keepRaw = true` in `setUpAll` |
| `JellyfinItem(…, raw: {})` built in code | `raw` is optional: leave it out |
| `publicInfo.raw['StartupWizardCompleted']`, `raw['LocalAddress']` | `startupWizardCompleted`, `localAddress` |
| `source.raw['RequiresOpening']`, `['OpenToken']`, `['LiveStreamId']` | `requiresOpening`, `openToken`, `liveStreamId` |

`JellyfinUserData.toJson()` writes the typed fields over `raw` when the
map was kept, and sends the typed fields alone when it was not.
`JellyfinItem.withUserData()` no longer needs `raw`.

`keepRaw` holds for every client on the isolate, and the connection
carries it to the background isolate a large answer is parsed on. A
model you build with `fromJson()` follows it too. Events keep their
`raw` frame either way, and so do `JellyfinServerConfiguration`,
`JellyfinRemoteSearchResult`, `JellyfinUser` (its `Policy` and
`Configuration`) and `JellyfinSeriesTimer`, whose map you edit or send
back.

## Removed

| 0.4.x | 0.5.0 |
| --- | --- |
| `jf.lyrics.forItem(itemId: id)` | `jf.audio.lyrics(itemId: id)`: the same request |
| `jf.liveTv.discoverTunersAlt()` | `jf.liveTv.discoverTuners()` |

## Concurrent GETs

A GET sent while the same GET is in flight, with the same URL, headers
and token, no longer goes out again: it waits for the first one's
answer, and each caller gets its own copy. Cancelling one caller leaves
the others waiting. A write sends what follows it alone, so a read after
a write never gets an answer from before it.

Nothing changes for an app, apart from fewer requests. A test that
counts requests to a fake server, or a fake that answers the same GET
differently each time, can see one request where it saw two. A GET
you send with `request()` that changes state on the server should pass
`coalesce: false`: it then goes alone and, like a write, keeps the GETs
asked for after it from joining one from before it. Turn joining off
for the whole client, or for one call:

```dart
final jf = JellyfinClient(credentials: credentials, coalesceGets: false);
await jf.request<Map<String, Object?>>('/path', coalesce: false);
```

# Migrating to 0.4.2

0.4.2 removes and renames nothing: code written for 0.4.1 compiles as it
is. It fixes defects, and some of the fixes change what a call does. Check
the ones below against your code.

## Calls that now throw

| Call | 0.4.1 | 0.4.2 |
| --- | --- | --- |
| `items.downloadUrl()`, `items.fileUrl()`, `plugins.imageUrl()`, `videos.attachmentUrl()` before `connect()` or `setSession()` | answered `null/…?ApiKey=` | throw a `state` error, as the other URL builders do |
| `JellyfinClient(baseUrl: …)` and `connect()` with a URL that is not `http://` or `https://` with a host | failed at the first request | throw a `state` error at once |
| `notifications.connect()` while another `connect()` is still opening | opened a second socket | throws a `state` error |
| `notifications.connect()` to a server that never ends the handshake | waited for ever | throws a `timeout` error after `connectTimeout` (15 seconds) |
| `user.authenticateWithQuickConnect()` answered without an `AccessToken` | returned an empty token | throws an `auth` error |
| `playlists.create()`, `user.create()`, `user.currentUser()`, `quickConnect.initiate()` answered without the id | returned a model with an empty id | throw a `parse` error |

## Calls that no longer throw

| Call | 0.4.1 | 0.4.2 |
| --- | --- | --- |
| `playlists.byId()`, `liveTv.channel()`, `recording()`, `program()`, `scheduledTasks.byId()`, `devices.info()`, `syncPlay.group()`, `lyrics.previewRemote()` for an id the server does not know | threw a `notFound` error | answer `null`, as `items.byId()` does |
| `items.list()`, `count()`, `byId()`, `resume()`, `root()`, `intros()`, `localTrailers()`, `specialFeatures()`, `latest()`, `library.userViews()`, `playlists.create()`, `items()`, `addItems()`, `audio.universalStreamUrl()` without a session user | threw a `state` error | leave `userId` out: the server acts for the token's user |

Code that caught `isNotFound` around one of the first group now gets
`null` instead; a `try`/`catch` kept around it still compiles and no
longer runs. Code that relied on the `state` error to notice a missing
sign-in should check `jf.isAuthenticated` itself: without a token the
server answers `401`, an `auth` error.

## Deprecated

| 0.4.1 | 0.4.2 |
| --- | --- |
| `jf.lyrics.forItem(itemId: id)` | `jf.audio.lyrics(itemId: id)`: the same request |
| `jf.liveTv.discoverTunersAlt()` | `jf.liveTv.discoverTuners()` |

Both still work.

## The token and other hosts

`request()`, `requestBytes()`, `requestStream()` and `downloadToFile()`
send the session token only to the connected server, its host and port.
A full URL to another host — artwork on a CDN, a metadata provider — is
requested without the `Authorization` header. If such a request must
carry it, name it yourself:

```dart
await jf.requestBytes(
  'https://other.example.com/file',
  extraHeaders: {'Authorization': myHeader},
);
```

`JellyfinException.path` and `message` read `REDACTED` where a URL had
the value of `ApiKey` or `api_key`. Code that parsed the token back out
of an exception no longer finds it; `body` and `cause` are unchanged.

## Values that changed

- `userData.update(itemId: id)` with neither `userData` nor `raw` sends
  an empty document. In 0.4.1 it sent `IsFavorite: false` and
  `Played: false`: if you relied on it to clear them, pass a
  `JellyfinUserData` that says so, or call `unmarkFavorite()` and
  `markUnplayed()`.
- `search.hints()` sends the session user when `userId` is not passed,
  so the hints are those of the user's libraries.
- A date the server never set comes as `null`, not as year 1:
  `JellyfinSession.lastPlaybackCheckIn` is the one seen.
- A model field typed as text is `null` when the server sent a JSON
  object or array there; it was the value's `toString()`.
- `JellyfinClient.close()` also closes the notifications socket.
  `clearSession()` and `disconnect()` still leave it open.
- A signed URL percent-encodes its token, and the calls that put a name
  in the path — a font, a subtitle language, a session command, an API
  key, a plugin version — encode it as one segment. Do not encode these
  values before passing them.

## Fakes and tests

- The sub-API fields of `JellyfinClient` (`jf.items`, `jf.playlists`, …)
  have no setter any more. A fake that implements `JellyfinClient` is not
  affected.
- `JellyfinNotificationsApi.connect()` has a new named parameter,
  `connectTimeout`: a fake that implements the class must add it to its
  own `connect()`, or it no longer compiles. Nothing else in 0.4.2 asks
  a fake for a change.
- `JellyfinUnknownEvent` has a new field, `isMalformed`, `false` unless
  its constructor is told otherwise.
- The integration suites run with `dart test -P integration
  test/integration`. With a preset, `--tags integration` does not narrow
  the run.

# Migrating to 0.4.0

0.4.0 targets Jellyfin 12.4 and needs a server from 12.0 on and Dart
3.10. It removes every member deprecated in 0.3, moves `artists` to the
people routes, and returns typed models where 0.3 returned maps. The
analyzer names every call to change.

## Dart and the server

| 0.3.x | 0.4.0 |
| --- | --- |
| Dart `^3.5.0` | Dart `^3.10.0` |
| Jellyfin 12.2 targeted | Jellyfin 12.4 targeted, 12.0 or later required |

Use a server from 12.0 on: 12.0 fixed security advisories, disables the
legacy authorization by default, and removed the `/emby` and
`/mediabrowser` prefixes. The package sends only the `MediaBrowser`
header and never used the prefixes.

## Removed members

| 0.3.x | 0.4.0 |
| --- | --- |
| `jf.musicGenres.list(parentId: music)` | `jf.genres.list(parentId: music)`: the same ids |
| `jf.musicGenres.byName(name: n)` | `jf.genres.musicGenre(name: n, parentId: music)` |
| `jf.trailers.list(…)` | `jf.items.list(includeItemTypes: [JellyfinItemKind.trailer], …)` |
| `jf.tmdb.clientConfiguration()` | gone, with no replacement; `jf.request('/Tmdb/ClientConfiguration')` while 12.x serves it |
| `instantMix.fromMusicGenre(name: n)`, `fromMusicGenreById(genreId: id)` | `instantMix.fromItem(itemId: id)` with the `MusicGenre` id |
| `instantMix.fromArtistByName(name: n)` | `instantMix.fromArtist(artistId: id)` with the `MusicArtist` id |
| `startup.configuration()`, `updateInitialConfiguration()`, `setRemoteAccess()` | `configuration.get()`, `update()`, `updateNamed(key: 'network', body: …)`; during the wizard, `jf.request('/Startup/Configuration', method: 'POST', data: …)` |
| `startup.firstUserAlt()` | `startup.firstUser()` |
| `liveTv.recordingGroups()`, `recordingsSeries()` | `liveTv.recordingFolders()`, `recordings()` |
| `hls.stopEncoding()` | `playback.stopped()` |
| `audio.lyricsRaw(itemId: id)` | `(await audio.lyrics(itemId: id))?.toLrc(enhanced: true)` |
| `e.isRetriable`, `type.isRetriable` | `e.isNetworkFailure`, or `e.isTransient` to include 5xx and 429 |
| `user.hasPassword`, `hasConfiguredPassword`, `hasConfiguredEasyPassword` | gone: Jellyfin 12 made them meaningless; `user.raw['HasPassword']` |

## Removed parameters

Each was ignored by the server, so removing it changes no request.

| 0.3.x | 0.4.0 |
| --- | --- |
| `liveTv.channels(searchTerm: q)` | filter the answer by name |
| `tvShows.nextUp(disableFirstEpisode: …)` | drop it |
| `videos.streamUrl(maxStreamingBitrate: b)`, `hls.videoMasterUrl()`, `videoVariantUrl()`, `videoLiveUrl()` with it | `videoBitRate:` and `audioBitRate:` |
| `subtitles.streamWithTicksUrl(segmentLength: n)` | `endPositionTicks:` |
| `playback.start(playMethod: 'Transcode')` | `playback.start(method: JellyfinPlayMethod.transcode)` |
| `playback.progress(playbackOrder: 'Shuffle', repeatMode: 'RepeatAll')` | `playback.progress(order: JellyfinPlaybackOrder.shuffle, repeat: JellyfinRepeatMode.all)` |

## Artists are people

Jellyfin 12 stores music artists as people and marks `/Artists`,
`/Artists/AlbumArtists` and `/Artists/{name}` obsolete, naming
`/Persons` as their successor. `artists` now asks `/Persons`, as Jellyfin
Web 12 does.

| 0.3.x | 0.4.0 |
| --- | --- |
| `artists.list()` → `/Artists` | `/Persons?personTypes=Artist` |
| `artists.albumArtists()` → `/Artists/AlbumArtists` | `/Persons?personTypes=AlbumArtist` |
| `artists.byName(name: n)` → `/Artists/{name}` | `/Persons?personTypes=Artist,AlbumArtist&searchTerm=n`, then `/Persons/{name}`: `null` unless an artist has that name, ignoring case |
| `sortBy:`, `descending:`, `genres:`, `genreIds:`, `tags:`, `officialRatings:`, `years:`, `mediaTypes:`, `minCommunityRating:`, `includeItemTypes:`, `excludeItemTypes:` | gone: `/Persons` has none of them |
| | `nameStartsWith:`, `nameStartsWithOrGreater:`, `nameLessThan:`, `enableImages:` |

The answers are `Person` items, with ids of their own. A person id filters
`items.list(artistIds:)` and `albumArtistIds:` like an artist id, and
scoped by `parentId` the lists match what `/Artists` answered. But a
person id seeds an empty instant mix and carries no MusicBrainz id. For
an instant mix, a sorted list or provider ids, use the `MusicArtist`
item:

```dart
// From a track.
final artistId = track.artistItems.first.id;

// Or by listing them. From 0.4.1, artists.musicArtists() lists the
// MusicArtist items of one library, sorted and filtered:
final musicArtists = await jf.artists.musicArtists(
  parentId: musicLibraryId,
  sortBy: const [JellyfinSortField.sortName],
);
final mix = await jf.instantMix.fromArtist(artistId: musicArtists.items.first.id);
```

`items.list(includeItemTypes: const [JellyfinItemKind.musicArtist])` lists
them too, but ignores `parentId`: it answers the artists of every
library.

An artist id stored by 0.3 is a `MusicArtist` id and keeps working with
`items.list()` and `instantMix`.

### Favourites and user data

Favourites, play counts and images belong to an item id, and a person's
id is not its `MusicArtist` id. So:

* `artists.list(isFavorite: true)` and `filters:` read the person's user
  data. An artist marked favourite in 0.3 was marked on its `MusicArtist`
  id, and drops out of these lists.
* `userData.setFavorite()` and `images.url()` with a person id act on the
  person, not on the `MusicArtist`.
* `item.type` is `'Person'`, not `'MusicArtist'`.

To keep 0.3 favourites, either list them from the `MusicArtist` items:

```dart
final favourites = await jf.items.list(
  includeItemTypes: const [JellyfinItemKind.musicArtist],
  isFavorite: true,
);
```

or move each one to its person, matched by name:

```dart
for (final old in favourites.items) {
  final person = await jf.artists.byName(name: old.name);
  if (person == null) continue;
  await jf.userData.setFavorite(itemId: person.id, isFavorite: true);
}
```

## Typed answers

These return typed answers instead of maps. Each model keeps the server's
map in `raw`, so `x['Name']` becomes `x.name`, or `x.raw['Name']` for a
field the model does not lift. `subtitles.getRemote()` is the exception:
it returns the subtitle text.

| Method | 0.4.0 |
| --- | --- |
| `apiKey.list()` | `List<JellyfinApiKey>` |
| `backup.list()`, `create()`, `manifest()` | `List<JellyfinBackupManifest>`, `JellyfinBackupManifest` |
| `branding.configuration()` | `JellyfinBrandingOptions` |
| `channels.features()`, `allFeatures()` | `JellyfinChannelFeatures`, a list of them |
| `collection.create()` | `JellyfinCollectionCreationResult`: `created['Id']` becomes `created.id` |
| `configuration.get()`, `defaultMetadataOptions()` | `JellyfinServerConfiguration`, `JellyfinMetadataOptions` |
| `dashboard.configurationPages()` | `List<JellyfinConfigurationPage>` |
| `devices.options()` | `JellyfinDeviceOptions` |
| `environment.directoryContents()`, `drives()`, `defaultDirectoryBrowser()` | `List<JellyfinFileSystemEntry>`, `JellyfinDefaultDirectoryBrowser` |
| `itemLookup.externalIdInfos()` | `List<JellyfinExternalIdInfo>` |
| `itemLookup.searchMovies()` and the other eight `search…()` | `List<JellyfinRemoteSearchResult>`; pass `result.raw` to `applySearchResult()` |
| `items.metadataEditorInfo()` | `JellyfinMetadataEditorInfo` |
| `library.themeMedia()`, `availableOptions()` | `JellyfinThemeMedia`, `JellyfinLibraryAvailableOptions` |
| `libraryStructure.list()` | `List<JellyfinVirtualFolder>` |
| `liveTv.timers()`, `seriesTimers()` | `JellyfinQueryResult<JellyfinTimer>`, `JellyfinQueryResult<JellyfinSeriesTimer>` |
| `liveTv.info()`, `guideInfo()` | `JellyfinLiveTvInfo`, `JellyfinGuideInfo` |
| `liveTv.channelMappingOptions()`, `setChannelMapping()` | `JellyfinChannelMappingOptions`, `JellyfinTunerChannelMapping` |
| `liveTv.addTunerHost()`, `discoverTuners()`, `discoverTunersAlt()` | `JellyfinTunerHost`, a list of them |
| `liveTv.tunerHostTypes()`, `lineups()` | `List<JellyfinNameIdPair>` |
| `liveTv.addListingProvider()`, `defaultListingProvider()` | `JellyfinListingsProvider` |
| `liveTv.defaultTimer()` | `JellyfinSeriesTimer` |
| `localization.countries()`, `cultures()`, `parentalRatings()` | `List<JellyfinCountry>`, `List<JellyfinCulture>`, `List<JellyfinParentalRating>` |
| `localization.options()` | `List<JellyfinNameValuePair>` |
| `packages.list()`, `byName()`, `repositories()` | `List<JellyfinPackageInfo>`, `JellyfinPackageInfo`, `List<JellyfinRepository>` |
| `playlists.userAccess()` | `JellyfinPlaylistUserPermission?` |
| `plugins.list()`, `manifest()` | `List<JellyfinPluginInfo>`, `JellyfinPluginManifest` |
| `remoteImage.list()`, `providers()` | `JellyfinRemoteImageResult`, `List<JellyfinImageProviderInfo>` |
| `startup.firstUser()` | `JellyfinStartupUser` |
| `subtitles.searchRemote()`, `fallbackFonts()` | `List<JellyfinRemoteSubtitle>`, `List<JellyfinServerFile>` |
| `subtitles.getRemote()` | `String?`: the subtitle text, not JSON |
| `system.storage()`, `logs()` | `JellyfinSystemStorage`, `List<JellyfinServerFile>` |
| `user.forgotPassword()`, `forgotPasswordPin()` | `JellyfinForgotPasswordResult`, `JellyfinPinRedeemResult` |
| `user.authProviders()`, `passwordResetProviders()` | `List<JellyfinNameIdPair>` |
| `userViews.groupingOptions()` | `List<JellyfinNameIdPair>` |
| `videos.additionalParts()` | `JellyfinQueryResult<JellyfinItem>`: iterate `.items` |

`configuration.getNamed()`, `plugins.configuration()` and
`liveTv.schedulesDirectCountries()` still return maps: each answers a
document whose shape depends on the key, the plugin or the provider.

A single-object answer of the wrong shape now throws a `parse` error, as
the lists already did. An empty answer is the model's defaults, except
for `collection.create()`: an answer without an id throws a `parse`
error.

## Events and other changes

- Frames that 0.3 surfaced as `JellyfinUnknownEvent` have their own
  types: `SyncPlayCommand`, `SyncPlayGroupUpdate`, `UserUpdated`,
  `UserDeleted`, `RestartRequired`, `ServerRestarting`,
  `ServerShuttingDown`, the four timer frames, the five plugin frames and
  `ActivityLogEntry`. A `switch` that matched them as
  `JellyfinUnknownEvent(messageType: 'UserUpdated')` matches
  `JellyfinUserUpdatedEvent()` instead.
- `JellyfinEvent` is sealed, so the 11 new event classes break a
  `switch` that lists every 0.3 event and has no `default` or `_` case.
  Add the cases, or a `_` case for the events the app ignores.
- `genres`, `images` and `notifications` gained `musicGenre()`,
  `pathUrl()`, `startActivityLog()` and `stopActivityLog()`. A fake that
  implements one of these sub-APIs must add them.
- `item.raw['Trickplay']` is `item.trickplay`, typed by media source id
  and width.
- `images.url()` and `pathUrl()` throw `ArgumentError` for a
  `percentPlayed` that is NaN or infinite.

# Migrating to 0.3.0

0.3.0 replaces Dio with `package:http`, names every id, types the values of
the list endpoints, and returns typed models where 0.2 returned maps. Most
apps need the first four sections.

## The transport is package:http

`JellyfinClient` takes any `http.Client`, or none for the default
`dart:io` one. Dio types are gone from the API.

| 0.2.x | 0.3.0 |
| --- | --- |
| `JellyfinClient(credentials: c, dio: myDio)` | `JellyfinClient(credentials: c, httpClient: myClient)` |
| Dio's `Response<T>`, `ResponseType`, `CancelToken` | `JellyfinResponse<T>`, `JellyfinResponseType`, `JellyfinCancelToken` |
| `on DioException`, `JellyfinException.fromDio` | `on JellyfinException` |
| `jf.fetchBytes(url)` | `jf.requestBytes(url)` |
| `e.isRetriable` | `e.isNetworkFailure`, or `e.isTransient` to include 5xx and 429 |

`res.data` keeps its shape: `jf.get<Map<String, Object?>>(path)` returns a
`JellyfinResponse<Map<String, Object?>>`.

Tests that injected a Dio `HttpClientAdapter` inject an `http.Client`
instead (`MockClient` from `package:http/testing.dart`, or a `BaseClient`
subclass) and read `request.url`.

To cancel what a page started, use a view of the client:

```dart
final token = JellyfinCancelToken();
final albums = await jf.withCancelToken(token).items.list(
  parentId: musicLibraryId,
  includeItemTypes: const [JellyfinItemKind.musicAlbum],
);
token.cancel(); // every pending call of the view fails with isCancelled
```

## Every id is a named parameter

Ids, names and keys were positional in some methods and named in others.
All are named.

| 0.2.x | 0.3.0 |
| --- | --- |
| `jf.items.byId(id)` | `jf.items.byId(itemId: id)` |
| `jf.playlists.delete(id)`, `byId(id)` | `jf.playlists.delete(playlistId: id)`, `byId(playlistId: id)` |
| `jf.userData.markFavorite(id)` | `jf.userData.markFavorite(itemId: id)` |
| `jf.userData.setFavorite(id, true)` | `jf.userData.setFavorite(itemId: id, isFavorite: true)` |
| `jf.musicGenres.byName('Rock')` | `jf.musicGenres.byName(name: 'Rock')` |
| `jf.lyrics.forItem(id)`, `jf.audio.lyrics(id)` | `jf.lyrics.forItem(itemId: id)`, `jf.audio.lyrics(itemId: id)` |

The analyzer names every call to change. A method whose only argument is
a request body keeps it positional.

## Typed kinds, fields and sort keys

The server answers a value it does not know with a wider result, so these
parameters take types instead of strings.

| 0.2.x | 0.3.0 |
| --- | --- |
| `includeItemTypes: ['MusicAlbum']` | `includeItemTypes: [JellyfinItemKind.musicAlbum]` |
| `fields: ['Genres', 'ChildCount']` | `fields: [JellyfinItemField.genres, JellyfinItemField.childCount]` |
| `sortBy: ['SortName']` | `sortBy: [JellyfinSortField.sortName]` |
| `mediaTypes: ['Audio']` | `mediaTypes: [JellyfinMediaType.audio]` |
| `filters: ['IsFavorite']` | `filters: [JellyfinItemFilter.isFavorite]` |
| `List<String> fields = JellyfinItemsApi.musicFields` | `List<JellyfinItemField> fields = JellyfinItemsApi.musicFields` |

`JellyfinItemKind.audio` and the other constants keep their names. A value
the package does not list is `JellyfinItemKind('Kind')`.

Playlist entry ids are a `JellyfinPlaylistEntryId`. `item.playlistItemId`
already is one; a stored string becomes one with
`JellyfinPlaylistEntryId(id)`.

## Typed answers

| 0.2.x | 0.3.0 |
| --- | --- |
| `(await jf.library.counts())['SongCount']` | `(await jf.library.counts()).songCount` |
| `system.endpointInfo()`, `utcTime()` → maps | `JellyfinEndpointInfo`, `JellyfinUtcTime` |
| `scheduledTasks`, `devices`, `images.listItemImages`, `lyrics.searchRemote`, `syncPlay.list` and `group`, `playlists.users` → maps | typed models |
| `activityLog.entries()` → list | a `JellyfinQueryResult` |
| `scheduledTasks.byId(id)`, `devices.info(id)`, `syncPlay.group(id)` | `null` when there is no such item |
| `item.raw['PlaylistItemId']` | `item.playlistItemId` |
| `item.raw['People']` | `item.people` |
| `item.raw['RecursiveItemCount']`, `raw['AlbumCount']` | `item.recursiveItemCount`, `item.albumCount` |

Each model keeps the server's map in `raw`. Maps and lists the API exposes
are `Object?` instead of `dynamic`: `raw['a']['b']` becomes
`(raw['a'] as Map<String, Object?>)['b']`.

## Final classes

Models, `JellyfinException`, `JellyfinCredentials` and
`JellyfinNotification` are `final`: build a model with its `fromJson`
instead of extending it. `JellyfinClient` and the sub-APIs stay open but
gained members (`close`, `withCancelToken`, `requestStream`, new
methods), so a fake that implements one must add them, or use
`noSuchMethod`.

## Genres, streams and lyrics

| 0.2.x | 0.3.0 |
| --- | --- |
| `musicGenres.list(parentId: music)` | `genres.list(parentId: music)`: the same ids |
| `genres.list(includeItemTypes: […])` without `parentId` | add the music library's `parentId`: unscoped ids give an empty instant mix |
| `playback.progress(playMethod: 'Transcode', repeatMode: 'RepeatAll')` | `playback.progress(method: JellyfinPlayMethod.transcode, repeat: JellyfinRepeatMode.all)` |
| a hand-built `/Audio/{id}/stream?audioCodec=…&maxStreamingBitrate=…` | `jf.audio.transcodedStreamUrl(itemId: id, audioCodec: 'aac', container: 'm4a', audioBitRate: …, playSessionId: …)` |
| a hand-built `/Audio/{id}/main.m3u8?…&container=ts` | `jf.hls.audioVariantUrl(itemId: id, segmentContainer: 'ts', …)` |
| a hand-built `/Items/{id}/Images/Primary?maxWidth=…` | `jf.images.url(itemId: id, maxWidth: 512, maxHeight: 512)` or `images.fetch(…)` |
| `audio.lyricsRaw(id)` | `(await audio.lyrics(itemId: id))?.toLrc(enhanced: true)` |

The old `musicGenres.list()`, the playback strings and `lyricsRaw()` still
work and are deprecated.

## Behavior changes

- A list or object answer of the wrong shape throws a `parse` error
  instead of returning an empty result.
- `playlists.rename()`, `update()` and `delete()` wait until a second has
  passed since this client last changed that playlist's entries.
- `images.url(backgroundColor:)` throws `ArgumentError` for a value that
  is not a hex colour.
- `JellyfinItemsApi.musicFields` no longer lists `AlbumPrimaryImageTag`;
  the server sends it on every track.
- In `request()`, a JSON string asked for as a `String` is decoded, an
  empty answer without a JSON content type is `null`, not `""`, a
  `List<int>` body is sent as bytes, and query values that are not
  strings are form-encoded.
- The wait for the response headers is bounded by `connectTimeout` plus
  `receiveTimeout`. An injected client brings its own connect timeout.
