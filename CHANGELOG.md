## [0.5.2] - 26-12-2026

**Added**
- `items.byIds()` reads items by id, in the order you ask for.
- `userData.update()` takes single fields, such as `position` or `rating`, and sends only those.
- `playback.start()` takes the position, the volume and the rest of the player's state.
- `JellyfinItem` has `providerIds`, `officialRating`, `communityRating`, `studios` and `taglines`.
- `JellyfinMediaSource` has `name` and the default audio and subtitle streams.
- `JellyfinMediaStream` has `displayTitle`, `isForced`, `isExternal`, `isHearingImpaired`, `channelLayout`, `width`, `height` and `videoRange`.
- `JellyfinUserData` has `unplayedItemCount`.
- `JellyfinSession` has `position`, `isPaused`, `isMuted` and `volumeLevel`.
- `JellyfinItem.duration` and `JellyfinUserData.position` are a `Duration`.
- `webSocketConnector` opens the notifications WebSocket your way, for a certificate of your own or a proxy.
- Responses have `finalUri`, the address that answered after any redirects.
- `isCertificateError` on the exception tells a refused certificate apart, and the retry policy does not repeat it.
- `notifications.closeCode` and `closeReason` say why the server closed the socket.

**Changed**
- A request for an empty id throws an `ArgumentError`. URL builders still accept one, and `images.fetch()`, `audio.lyrics()` and `subtitles.fetch()` return `null`.
- `genres.byName()` and the other lookups by name return `null` when the server answers with an empty entry.
- `JellyfinUserData.copyWith()` keeps `likes` and `rating` in step.
- A `GET` sent with `coalesce: false` is no longer repeated by the retry policy.
- Behind a redirect from `http` on port 80 to `https` on port 443 of the same host, reads keep the token, and a write fails with an error that names the new address.
- `ping()` is true only when the answer names a server.

**Fixed**
- `userData.update()` sends the rating, so a record you read and write back keeps it.
- `addItems()` and `removeItems()` of playlists and collections, and `library.deleteItems()`, take any number of ids: they go in groups of 100, and stop with a `state` error if the user or the server changes halfway.
- `close()` stops a notifications socket that is still connecting, outside the browser.
- A token refused by the notifications socket is an `auth` error with the status code.
- A request that is sent again after another user has signed in no longer returns the new user's data: it fails with its own error.
- A resumed download that has to start over fails if another user has signed in meanwhile, and never goes on from the bytes of an older version.
- A user name and password in the server URL no longer appear in exceptions.

## [0.5.1] - 23-12-2026

- New README, guides, images and logo.

## [0.5.0] - 14-12-2026

**Breaking**
- `lyrics.forItem()` and `liveTv.discoverTunersAlt()`, deprecated in 0.4.2, are gone.
- Identical requests made at the same time are sent once. This only matters to tests that count requests.
- `raw` is `null` unless you turn on `JellyfinClient.keepRaw`. See [MIGRATION.md](MIGRATION.md).

**Added**
- `JellyfinClient(coalesceGets: false)` sends every request on its own, as before.
- `JellyfinSystemInfo` has `localAddress` and `startupWizardCompleted`.
- `JellyfinMediaSource` has `requiresOpening`, `openToken` and `liveStreamId`, to open live streams.

**Changed**
- Models take about a quarter of the memory without `raw`.
- A page of 1000 tracks is parsed in half the time.
- `JellyfinItem.withUserData()` also works on items you create yourself.

## [0.4.4] - 14-12-2026

**Added**
- `downloadToFile(resume: true)` goes on from where an interrupted download stopped.
- `downloadToFile(progressInterval:)` limits how often `onProgress` is called.
- `JellyfinPaging` can fetch the next page while you use the current one, with `prefetch: true`.
- `notifications.connect(idleTimeout:)` ends the stream when the server has been silent for 60 seconds.
- `JellyfinItem.withUserData()` updates a favourite or a played mark on screen before the server confirms it.
- `JellyfinClient(maxConnectionsPerHost:)` limits the connections to one server.
- `items.resume()`, `items.latest()` and the lists of artists, genres and studios have options to ask for less data.

**Changed**
- `notifications.connect()` throws if `idleTimeout` is not longer than `keepAliveInterval`.

**Fixed**
- A `notifications.connect()` that times out no longer leaves a connection attempt open.

## [0.4.3] - 14-11-2026

**Added**
- `playlists.info()` tells whether a playlist is public, who it is shared with and which entries it has.

**Changed**
- A redirect to another host never takes your token there, even when you set it through `extraHeaders`.
- Redirects that go in circles, or more than five in a row, are an `unknown` error.

## [0.4.2] - 14-11-2026

**Added**
- `notifications.connect(connectTimeout:)` gives up after 15 seconds by default.
- `JellyfinUserData.rating`, and `key`, `id` and `name` on `JellyfinTaskResult`.
- `JellyfinDisplayPreferences.copyWith()` and `JellyfinUnknownEvent.isMalformed`.

**Changed**
- The token goes only to the connected server. A full URL to another host is requested without it. See [MIGRATION.md](MIGRATION.md).
- Reading one thing by its id always answers `null` when the server does not have it.
- Calls that need a user no longer throw without one: the server uses the owner of the token.
- URL builders throw a `state` error before `connect()`, and `connect()` throws one for a URL without `http://` or `https://`.
- A sign-in or a creation that the server answers without a token or an id throws an error.
- `lyrics.forItem()` and `liveTv.discoverTunersAlt()` are deprecated: use `audio.lyrics()` and `liveTv.discoverTuners()`.

**Fixed**
- `mediaInfo.bitrateTestBytesLength()` returns the length instead of throwing.
- `userData.update()` without data no longer clears the favourite and the played mark.
- `JellyfinClient.close()` also closes the notifications.
- Error messages no longer contain the token of a signed URL.
- Tokens and names with special characters work in every URL.
- A date that the server never set is `null` instead of the year 1.

## [0.4.1] - 8-11-2026

**Added**
- `artists.musicArtists()` and `musicAlbumArtists()` list the artists of one library, sorted and filtered. Their ids work for favourites and instant mixes.

## [0.4.0] - 8-11-2026

**Breaking**
- The package needs Dart 3.10, and is made for Jellyfin 12.4.
- `artists` returns `Person` items with ids of their own, because Jellyfin 12 stores artists as people. Favourites marked before do not show in these lists.
- 67 methods return typed models instead of maps.
- `JellyfinEvent` is sealed and has 11 new events, so a `switch` over it needs new cases.
- `hasPassword`, `hasConfiguredPassword` and `hasConfiguredEasyPassword` are gone from `JellyfinUser`.
- `images.url()` throws an `ArgumentError` for a `percentPlayed` that is not finite.
- Everything deprecated in 0.3 is gone, with `musicGenres`, `trailers`, `tmdb` and the parameters that the server ignores. See [MIGRATION.md](MIGRATION.md).

**Added**
- `genres.musicGenre()` finds a music genre by name.
- `JellyfinItem.trickplay` describes the preview images of a video, and which one to show at a given time.
- `images.pathUrl()` builds an image URL without a query.
- Typed events for SyncPlay, users, plugins, timers, the server's restarts and its activity log.
- `JellyfinSession.nowPlayingQueue` and `playlistItemId`.
- `JellyfinException.body` holds the whole answer of a failed request.

**Changed**
- An empty value in `extraHeaders` removes that header from the request.

## [0.3.2] - 2-11-2026

**Changed**
- The README is shorter, and the guides moved to the API reference.

## [0.3.1] - 11-10-2026

**Changed**
- The package has a new icon.

## [0.3.0] - 11-10-2026

**Breaking**
- The package uses `package:http` instead of Dio. Pass your own client as `httpClient:`.
- Every id, name and key is a named parameter.
- Item types, fields, sort keys, media types and filters have types of their own instead of strings.
- Many methods return typed models instead of maps, and the maps that are left hold `Object?` instead of `dynamic`.
- Models and exceptions are `final`.
- An answer of the wrong shape throws a `parse` error instead of giving an empty list. See [MIGRATION.md](MIGRATION.md).

**Added**
- `withCancelToken()` cancels everything a page has started, and `close()` ends the client.
- `JellyfinRetryPolicy` repeats failed reads, if you turn it on.
- `JellyfinException` has `isNetworkFailure`, `isTransient`, `isNotFound`, `isCancelled` and `retryAfter`.
- `downloadToFile()`, in `package:dart_jellyfin/io.dart`, and `requestStream()`.
- Typed events, through `stream.events()`.
- `audio.transcodedStreamUrl()` converts a track to a given bitrate, for downloads.
- Lyrics timed word by word, with `JellyfinLyricLine.cues` and `toLrc(enhanced: true)`.
- `JellyfinPaging` goes through long lists.
- `JellyfinItem` has fields for loudness, artwork, people and item counts, and `images.url()` more ways to size an image.

**Changed**
- Large answers are read on a background isolate.
- `playlists.rename()`, `update()` and `delete()` wait up to a second after a change to the entries, which the server needs.
- `isRetriable`, `musicGenres.list()`, `audio.lyricsRaw()` and the parameters that the server ignores are deprecated.

**Fixed**
- Subtitles keep their accented characters.
- An answer that is cut short fails instead of coming back incomplete.

## [0.2.1] - 22-09-2026

**Changed**
- Large answers are decoded on a background isolate, unless you pass your own `Dio`.

## [0.2.0] - 9-09-2026

**Breaking**
- `library.criticReviews()`, `environment.networkShares()` and `liveTv.recordingGroup()` are gone, because Jellyfin 12 removed them.
- `playback.legacyStart()`, `legacyProgress()` and `legacyStopped()` are gone: use `start()`, `progress()` and `stopped()`.

**Added**
- `library.collections()` lists the collections that include an item.
- `persons.list()` takes `startIndex`, `parentId` and filters on the first letters of the name.

**Changed**
- The methods that Jellyfin 12 marks as obsolete are deprecated.
- `JellyfinUser` no longer requires `hasPassword`, `hasConfiguredPassword` and `hasConfiguredEasyPassword`.

**Fixed**
- Signed URLs and notifications work with Jellyfin 12, which rejects the old form of the token.

## [0.1.1] - 11-08-2026

**Breaking**
- `items.list()` takes `genreIds`, `artistIds` and `albumIds` as lists, and `library.similarItems()` does the same with `excludeArtistIds`.
- `items.list()` and `playlists.items()` ask for no extra fields by default: pass `fields: JellyfinItemsApi.musicFields`.
- `JellyfinItemsApiFieldsAdapter` is gone: use `JellyfinItemsApi.musicFields`.
- `tvShows.episodes()` takes one `sortBy`.

**Added**
- `items.list()` and `items.count()` take many more filters, such as `years`, `tags`, `isFavorite` and `nameStartsWith`.
- `genres.list()` and `musicGenres.list()` take `descending`.

**Fixed**
- `artists.list()` and `albumArtists()` filter by more than one genre.
- `tvShows.episodes()` sorts.
- Filters work with values that contain a comma or a pipe.

## [0.1.0] - 30-06-2026

**Breaking**
- `JellyfinDeviceProfile.directPlayProfiles` is a list of `JellyfinDirectPlayProfile`.
- `images.userImageUrl()` and `splashscreenUrl()` take only `tag` and `format`.
- `mediaInfo.info()` takes only `itemId` and `userId`: use `postedInfo()` for the rest.
- `liveTv.recordings()` has no `groupId`, `liveTv.recordingsSeries()` has new parameters, and `trailers.list()` has no `includeItemTypes`.
- `liveTv.channels()` keeps the server's order by default.
- `criticReviews()` returns typed results.
- `notifications.connect()` returns a `Future`, and throws if the connection fails.

**Added**
- `JellyfinPlayCommand` has the ways to start playback on another device.
- Image URLs take `fillWidth`, `fillHeight` and `format`, and can show progress and unplayed counts.
- `request()` and `requestBytes()` can be cancelled.

**Changed**
- `artists.list()` and `albumArtists()` sort, and `user.list()` filters hidden and disabled accounts.
- The `userData` methods take a `userId`, and `markPlayed()` a date.
- `JellyfinClient.fetchBytes` is deprecated: use `requestBytes`.

**Fixed**
- Sharing playlists, sending messages to a session, uploading images and changing another user's password work.
- `items.latest()` returns all the recent items by default.
- `hls.stopEncoding()` and the trickplay playlist URL work.
- Names with special characters work in the sign-in and in `instantMix.fromMusicGenre()`.

## [0.0.2] - 25-05-2026

**Fixed**
- Small fixes.

## [0.0.1] - 25-05-2026

**Added**
- Initial release, for Jellyfin 10.11.9: sign-in, libraries, playlists, images, audio streaming, lyrics, playback reports, search and favourites.
