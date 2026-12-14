## [0.5.0] - 14-12-2026

### All platforms
**Breaking**
- A model's `raw` is a `Map<String, Object?>?` and is `null` unless `JellyfinClient.keepRaw` is on. 50 held pages of 1000 tracks took 772 MB with the map and take 58 MB without it. Code that reads `raw` fails to compile until it handles `null`. `JellyfinServerConfiguration`, `JellyfinRemoteSearchResult`, `JellyfinUser` and `JellyfinSeriesTimer` keep a non-null `raw`, because that map is what you edit or send back. Change `keepRaw` between requests, not while one is in flight. Events keep their frame.
- `JellyfinUserData.toJson()` writes over `raw` only when `raw` was kept, so without `keepRaw` it sends the typed fields alone.
- `lyrics.forItem()` and `liveTv.discoverTunersAlt()`, deprecated in 0.4.2, are gone: `audio.lyrics()` and `liveTv.discoverTuners()` send the same requests.
- A GET sent while the same GET is in flight waits for that one's answer instead of going out again (see Added). A test that counts requests to a fake server sees one where it saw two.

**Added**
- `JellyfinClient.keepRaw`: whether models keep the JSON they were read from, for every client on the isolate. It reaches the background isolate a large answer is parsed on.
- `JellyfinClient(coalesceGets:)`, on by default: concurrent callers of one GET, with the same URL, headers and token, share a single request. Each caller gets its own copy of the answer. Cancelling one caller leaves the others waiting, and the request is aborted only when every caller has cancelled. A write (`POST`, `PUT`, `DELETE`) sends what follows it alone, so a read after a write never gets an answer from before it. `false` sends every GET on its own. `request(coalesce: false)` sends one GET alone, for a GET that changes state on the server or whose answer is good once: like a write, it keeps a GET asked for after it from joining one from before it.
- `JellyfinSystemInfo.localAddress` and `startupWizardCompleted`.
- `JellyfinMediaSource.requiresOpening`, `openToken` and `liveStreamId`, for opening a live stream.

**Changed**
- An ISO timestamp in the shape Jellyfin sends is read without `DateTime.tryParse`: a page of tracks builds in about half the time (1000 tracks, AOT: 7.77 ms before, 4.00 ms after). Any other shape still goes through `DateTime.tryParse`.
- `JellyfinItem.withUserData()` builds the item from its fields, so it also works on an item built in code.

### Docs
- The Raw requests topic has a section on `raw` and `keepRaw`.
- The Client and sign-in topic's options table names `maxConnectionsPerHost` and `coalesceGets`, and says what cancelling a joined GET does.
- The Playback negotiation and reporting topic opens a live stream with `openToken` and `liveStreamId`.

### Tests and CI
- The Node job runs the coalescing tests.
- `keepRaw` is tested on the caller's isolate and on the background one.

## [0.4.4] - 14-12-2026

### All platforms
**Added**
- `notifications.connect(idleTimeout:)`, 60 seconds by default: a socket on which nothing arrives for that long gets a `timeout` error and ends, and is closed. The server answers every `KeepAlive` at once, so the silence means it is gone; the stream stayed open for ever on a connection that died without a word. `null` turns the check off. A fake that implements `JellyfinNotificationsApi` must add the parameter.
- `JellyfinUserData.raw`, `copyWith()` and `toJson()`.
- `JellyfinItem.withUserData()`: the item with other user data, for an interface that shows a favourite, a played mark or a position before the server confirms it.
- `enableTotalRecordCount` on `artists.musicArtists()`, `musicAlbumArtists()`, `genres.list()`, `studios.list()` and `items.resume()`: `false` spares the server a count of every matching row on each page. They are the list routes of the 12.4 document that read it and had no switch.
- `items.resume()` and `latest()` take `fields`, `imageTypeLimit`, `enableImageTypes` and `enableUserData`, and `items.list()` and the artist lists take `enableImageTypes`, to trim a home row: a lean `latest()` is 800 bytes on 12.4 instead of 1 034.
- `downloadToFile(resume:)` keeps `<path>.part` after a dropped connection or a cancellation, and the next call asks for the rest only, with `If-Range`: a file changed on the server meanwhile is sent whole. Checked on 12.4 with `Last-Modified`.
- `downloadToFile(progressInterval:)` calls `onProgress` after the first chunk, then at most once per interval, and at the end. At 100 MB/s it ran about 960 times a second.
- `JellyfinClient(maxConnectionsPerHost:)` caps the sockets the default client opens to one host. 100 concurrent requests over HTTPS on a new client cost 100 TLS handshakes, 140 ms on loopback, and 33 ms with a cap of 16. No cap by default.
- `JellyfinPaging.pages(prefetch:)` and `items(prefetch:)` send the next page's request before handing over a page.

**Fixed**
- A `notifications.connect()` whose handshake times out aborts its TCP connect. A connect to an address that never answered went on for the system's limit, about two minutes after the `timeout` error, holding a socket and keeping the isolate alive: an app that retried stacked them. It ends with the timeout now.

**Changed**
- `notifications.connect()` throws an `ArgumentError` through its future when `idleTimeout` is not longer than `keepAliveInterval`. A `keepAliveInterval` of 60 seconds or more now needs `idleTimeout: null`, or a longer one; the server closes a socket after 60 seconds without a keep-alive anyway.
- A request body is encoded to UTF-8 JSON in one pass.

### Docs
- What pauses the calling isolate while a worker parses a page is the garbage collection of the isolate group, not the hop back: 15-30 ms for 16 MB, under a millisecond for 100 items. Fetch pages.
- `search.hints()` says to pass a `limit`: without one the server answers every match on each keystroke.
- The Images topic says quality weighs more than the format: a 300 px cover was 53.6 KB as JPEG, 13.4 KB as WebP at quality 80.
- The Events topic has a reconnection loop: it reads the state again after each `connect()`, since the gap is not replayed, and waits longer after each failure.

### Tests and CI
- The integration libraries read only the disk: the album cover is a `folder.jpg` the bootstrap writes, and MusicBrainz and TheAudioDb are off. The weekly run failed twice when MusicBrainz was busy, as the cover came from a real release the server had matched.
- The `parentId` scoping test makes the library of another kind it needs, instead of using one another suite running alongside might have made.

## [0.4.3] - 14-11-2026

### All platforms
**Added**
- `playlists.info()` reads whether a playlist is public, the users it is shared with and the ids of its entries (`GET /Playlists/{playlistId}`), as a `JellyfinPlaylistInfo`. It is the only read of the flag `update(isPublic:)` writes; `null` on a `404`.

**Changed**
- `request()`, `requestBytes()`, `requestStream()` and `downloadToFile()` follow redirects themselves and choose the headers of every hop. A hop to another host carries the client's identity without the token: `dart:io` dropped the whole `Authorization` header there.
- A hop to another host loses an `Authorization`, a `Cookie` and a legacy token header (`X-Emby-Token`, `X-MediaBrowser-Token`, `X-Emby-Authorization`) named in `extraHeaders`: `dart:io` copied all but the first two. Other extra headers go on.
- A redirect loop, a sixth redirect and a `Location` that is not an `http` URL are `unknown` errors with the status of the redirect.
- A redirect without a `Location` is an error with its status.
- A client passed as `httpClient` is asked not to follow redirects, since the connection does.
- In a browser the redirect is the browser's to follow: nothing changes there.

### Tests and CI
- The coverage check names the 14 operations of the pinned API document left without a typed wrapper, each with its reason, and fails on one more: the count it compared with a floor passed a document with new routes.
- The weekly upstream check fails when api.jellyfin.org has operations the pinned document lacks, or the other way round: it printed them in a passing run.
- Redirects are tested against two local servers, a signed URL among them: its `ApiKey` stays with the server.

## [0.4.2] - 14-11-2026

### All platforms
**Fixed**
- `mediaInfo.bitrateTestBytesLength()` returns the length: it threw a `parse` error on every call.
- `userData.update(itemId:)` without `userData` or `raw` sends an empty document: it cleared the favourite and the played flag.
- Without a session user, `liveTv`, `instantMix`, `videos.additionalParts()`, `mediaInfo.info()` and `postedInfo()` leave `userId` out: they sent it without a value.
- `search.hints()` sends the session user when `userId` is not passed.
- A `withCancelToken()` view waits out a playlist entry write made through its client before `rename()`, `update()` and `delete()`, and the other way round. Cancelling the view's token ends the wait.
- Jellyfin 12.4 still loses a rename sent at once after an entry write, as 12.2 did.
- `JellyfinClient.close()` closes the notifications socket and its keep-alive timer.
- `notifications.connect()` while another `connect()` is still opening throws a `state` error: both opened a socket and the first one leaked.
- A handshake that fails closes its socket. A `close()` still in flight no longer tears down a connection opened meanwhile. A socket error carries its `cause`.
- The session token goes in the `Authorization` header to the connected server only, its host and port: `request()`, `requestBytes()` and `requestStream()` sent it to any host of a full URL.
- `JellyfinException.path` and `message` read `REDACTED` for the value of `ApiKey` and `api_key`, so a failed download of a signed URL no longer puts the token in a log. `body` and `cause` are kept as they came.
- `items.downloadUrl()` and `fileUrl()`, `plugins.imageUrl()` and `videos.attachmentUrl()` throw a `state` error without a base URL or a token: they answered `null/…?ApiKey=`.
- The token is percent-encoded in every signed URL and in the socket URL.
- A font name, a subtitle language, a session command, an API key, a plugin version and a live stream container are percent-encoded as one path segment.
- A date the server never set, `0001-01-01`, is `null`: `JellyfinSession.lastPlaybackCheckIn` read year 1.
- A JSON object or array where a text is expected is `null`, not its `toString()`.

**Changed**
- `user.authenticateWithQuickConnect()` throws an `auth` error for an answer without an `AccessToken`, as `authenticateByName()` does.
- `playlists.create()`, `user.create()`, `user.currentUser()` and `quickConnect.initiate()` throw a `parse` error for an answer without the id; `quickConnect.state()` throws for an empty answer.
- A read of one thing by id answers `null` on a `404`: `playlists.byId()`, `liveTv.channel()`, `recording()` and `program()`, `scheduledTasks.byId()`, `devices.info()`, `syncPlay.group()` and `lyrics.previewRemote()` threw a `notFound` error, where `items.byId()` and `user.byId()` answered `null`.
- One rule for `userId`: it is sent when the session has one and left out otherwise, and the server then acts for the token's user. `items` (`list()`, `count()`, `byId()`, `resume()`, `root()`, `intros()`, `localTrailers()`, `specialFeatures()`, `latest()`), `library.userViews()`, `playlists` (`create()`, `items()`, `addItems()`) and `audio.universalStreamUrl()` threw a `state` error without a session user.
- `connect()` and the `baseUrl` of the constructor throw a `state` error for a URL that is not `http://` or `https://` with a host.
- Transport errors are classified by their type, not by their text.
- `JellyfinClient` builds each sub-API on first use, and a `withCancelToken()` view builds only those it uses. The sub-API fields have no setter.

**Deprecated**
- `lyrics.forItem()`: `audio.lyrics()` is the same request.
- `liveTv.discoverTunersAlt()`: `discoverTuners()` asks the route without the typo and answers the same.

**Added**
- `notifications.connect(connectTimeout:)`, 15 seconds by default: a handshake that takes longer throws a `timeout` error. A fake that implements `JellyfinNotificationsApi` must add the parameter.
- `JellyfinUserData.rating`, and `JellyfinTaskResult.key`, `id` and `name`.
- `JellyfinUnknownEvent.isMalformed`: whether the frame is of a known type with `Data` of the wrong shape, or of a type the package does not know.
- `JellyfinDisplayPreferences.copyWith()`.
- `toString()` on `JellyfinItem`, `JellyfinUser`, `JellyfinSession` and `JellyfinQueryResult`.

### Internal
- The sub-APIs share their query entries, their `404` handling and their URL signing instead of repeating them.
- The models are libraries by domain, exported by `jellyfin_models.dart`; `jellyfin_server_models.dart` is gone. The command and playback vocabularies live in `jellyfin_vocabulary.dart`. The public library exports the same names.

### Docs
- The Events topic says when the notifications stream ends, and that nothing reconnects it.
- One library's artists come from `artists.musicArtists()`: `items.list()` and the migration guide pointed to lists that answer `Person` items or ignore `parentId`.
- `genres.list()` without `parentId` can miss a music genre on a fresh server, and `instantMix.fromArtist()` is empty for an artist whose genres no track shares.
- `401` and `403` are both `auth`: `statusCode` tells them apart.

### Tests and CI
- CI runs the tests compiled to JavaScript on Node, the lowest dependency versions, and each week the integration suite and the upstream API document check.
- A plain `dart test` no longer reaches the network: the upstream check is tagged `network`.
- The notifications socket, the JSON readers and twenty sub-APIs that had none have unit tests.
- The integration suite passes on a server built from nothing.
- The floor of the coverage check is the measured value, 331 of 346 operations.

## [0.4.1] - 8-11-2026

### All platforms
**Added**
- `artists.musicArtists()` and `musicAlbumArtists()` list the `MusicArtist` items of one library, through `GET /Artists` and `/Artists/AlbumArtists`, obsolete in Jellyfin 12 and answered by 12.4.
- Their ids are those of `/Items`: they keep the artist's favourite and played state, seed an instant mix and carry the MusicBrainz id, which a `Person` from `artists.list()` does not.
- They take `parentId`, which `/Items` ignores for `MusicArtist`, `sortBy` and `descending`, `genreIds`, `genres`, `years`, `isFavorite` and `filters`.

### Docs
- The Library topic shows how to list one library's `MusicArtist` items.

## [0.4.0] - 8-11-2026

### All platforms
**Breaking**
- The package needs Dart `3.10` or later.
- Every member deprecated in 0.3 is gone.
- `musicGenres`, `trailers` and `tmdb` are gone from `JellyfinClient`, with `JellyfinMusicGenresApi`, `JellyfinTrailersApi` and `JellyfinTmdbApi`.
- `startup.configuration()`, `updateInitialConfiguration()`, `setRemoteAccess()` and `firstUserAlt()`, `instantMix.fromMusicGenre()`, `fromMusicGenreById()` and `fromArtistByName()`, `liveTv.recordingGroups()` and `recordingsSeries()`, `hls.stopEncoding()` and `audio.lyricsRaw()` are gone.
- The parameters the server ignores are gone: `liveTv.channels(searchTerm:)`, `tvShows.nextUp(disableFirstEpisode:)`, `maxStreamingBitrate` on `videos.streamUrl()` and the video HLS builders, `subtitles.streamWithTicksUrl(segmentLength:)`, and the `playMethod`, `playbackOrder` and `repeatMode` strings of `playback.start()` and `progress()`.
- `JellyfinException.isRetriable` and `JellyfinErrorType.isRetriable` are gone: use `isNetworkFailure`, or `isTransient`.
- `JellyfinUser.hasPassword`, `hasConfiguredPassword` and `hasConfiguredEasyPassword` are gone, as Jellyfin 12 made them obsolete. `raw` still has them.
- `artists` asks `GET /Persons`, which Jellyfin 12 names as the successor of the obsolete `/Artists` routes.
- `artists.list()` answers the people credited as `Artist`, `albumArtists()` those credited as `AlbumArtist`, and `byName()` the artist or album artist of that name, or `null`.
- The artists are `Person` items, with ids of their own.
- `artists.list()` and `albumArtists()` lose `sortBy`, `descending`, `genres`, `genreIds`, `tags`, `officialRatings`, `years`, `mediaTypes`, `minCommunityRating`, `includeItemTypes` and `excludeItemTypes`, which `/Persons` does not have.
- `artists.list()` and `albumArtists()` take `nameStartsWith`, `nameStartsWithOrGreater`, `nameLessThan` and `enableImages`.
- `isFavorite:` and `filters:` of `artists` read the person's user data, so artists marked favourite through their `MusicArtist` id drop out.
- 67 methods that returned maps return typed answers. 66 return models with `raw`: the admin, live TV, metadata lookup, localization, plugin, package, backup, storage, log and account endpoints, and `videos.additionalParts()`, a `JellyfinQueryResult<JellyfinItem>`.
- `subtitles.getRemote()`, the 67th, returns the subtitle text, a `String?`, as the route answers a file, not JSON.
- A typed single-object answer of the wrong shape throws a `parse` error.
- An empty single-object answer gives the model's defaults, except for `collection.create()`, which throws a `parse` error for an answer without an id.
- `images.url()` and `pathUrl()` throw `ArgumentError` for a `percentPlayed` that is not finite.
- `JellyfinEvent` is sealed and has 11 new subclasses, so a `switch` on it without a `default` or `_` case no longer compiles until it handles them.
- `JellyfinUnknownEvent` no longer stands for the frames that have a typed event.
- `genres`, `images` and `notifications` have new members (`musicGenre()`, `pathUrl()`, `startActivityLog()` and `stopActivityLog()`), so a fake that implements one must add them.

**Added**
- `genres.musicGenre(name:, parentId:)`: the `MusicGenre` item of a music library, by name, ignoring case.
- `JellyfinItem.trickplay`, typed as `JellyfinTrickplayInfo` by media source and width, with `thumbnailAt()`, `tileIndexAt()` and `tileOffsetAt()`.
- `images.pathUrl()`: the item image route, with its size, format and version in the path.
- Typed events: `JellyfinSyncPlayCommandEvent`, `JellyfinSyncPlayGroupUpdateEvent`, `JellyfinUserUpdatedEvent`, `JellyfinUserDeletedEvent`, `JellyfinRestartRequiredEvent`, `JellyfinServerRestartingEvent`, `JellyfinServerShuttingDownEvent`, `JellyfinTimerEvent`, `JellyfinPluginInstallationEvent`, `JellyfinPluginUninstalledEvent` and `JellyfinActivityLogEvent`.
- `notifications.startActivityLog()` and `stopActivityLog()`.
- `JellyfinSession.nowPlayingQueue`, as `JellyfinQueueItem`s with `raw`.
- `JellyfinSession.playlistItemId`, the queue entry playing now.
- `JellyfinItemCounts.trailerCount` and `programCount`.
- For Jellyfin 13.0, ignored by 12.x: `JellyfinItemCounts.audioBookCount`, and `vttTimestampMapMpegts` on `subtitles.streamUrl()`, `streamWithTicksUrl()` and `playlistUrl()`.
- `JellyfinException.body`, the whole body of an error answer, where `message` holds at most its first 512 bytes.
- An empty value in `extraHeaders` removes that header from the request.
- A CI workflow: analysis at the SDK floor and on stable, formatting, tests, a publish dry run, the transport drift check and, on demand, the integration suite.

**Changed**
- The pinned API document is Jellyfin `12.4`, and the integration stack runs `12.4`.
- The package description lists every platform, the web included.
- The coverage check counts operations, each a method and a path. It skips comments, and counts the routes whose URL is built from parts.
- The floor of the coverage check is the measured value, 329 of 346 operations.

## [0.3.2] - 2-11-2026

### Docs
- A shorter README, with the guide moved to topics of the API reference.

## [0.3.1] - 11-10-2026

### Changed
- The package icon is a white mark on the navy disc.

## [0.3.0] - 11-10-2026

A revision of the whole package, for Jellyfin `12.2`. See [MIGRATION.md](MIGRATION.md) for the changes to make in an app.

### Breaking
- The transport is `package:http`, not Dio. Pass any `http.Client` as `httpClient:` (`dio:` is gone). `request()` and its siblings return a `JellyfinResponse<T>` and take a `JellyfinResponseType` and a `JellyfinCancelToken`. `JellyfinException.fromDio` and `fetchBytes()` are gone.
- Every id, name and key is a named parameter: `items.byId(itemId: …)`, `playlists.delete(playlistId: …)`, `userData.setFavorite(itemId: …, isFavorite: …)` and so on. A method whose only argument is a request body keeps it positional.
- `includeItemTypes`, `excludeItemTypes`, `fields`, `sortBy`, `mediaTypes` and `filters` (and `suggestions.list()`'s `type` and `mediaType`, `sessions.postCapabilities()`'s `playableMediaTypes`) take `JellyfinItemKind`, `JellyfinItemField`, `JellyfinSortField`, `JellyfinMediaType` and `JellyfinItemFilter` instead of strings, so a misspelled value no longer compiles. A value the package does not list is `JellyfinItemKind('Kind')`.
- Playlist entry ids are a `JellyfinPlaylistEntryId`: `JellyfinItem.playlistItemId`, `playlists.removeItems(entryIds:)` and `moveItem(playlistItemId:)`.
- `system.endpointInfo()`, `utcTime()`, `scheduledTasks.list()`, `byId()`, `library.counts()`, `devices.list()`, `info()`, `activityLog.entries()`, `images.listItemImages()`, `lyrics.searchRemote()`, `syncPlay.list()`, `group()` and `playlists.users()` return typed models instead of maps. `scheduledTasks.byId()`, `devices.info()` and `syncPlay.group()` return `null` when there is no such item.
- The API exposes `Object?` instead of `dynamic` in its maps and lists.
- Models, `JellyfinException`, `JellyfinCredentials` and `JellyfinNotification` are `final`. `JellyfinClient` and the sub-APIs gained members, so a fake that implements one must add them.
- A list or object answer of the wrong shape throws a `parse` error instead of returning an empty result.
- `JellyfinItemsApi.musicFields` no longer lists `AlbumPrimaryImageTag`, which is not a field: the server sends it on every track.
- `images.url(backgroundColor:)` throws `ArgumentError` for a value that is not a hex colour.
- `JellyfinLyricLine.toLrcLine()` truncates timestamps to the centisecond instead of rounding them.
- In `request()`, a JSON string body asked for as a `String` is decoded, and an empty answer without a JSON content type is `null`, not `""`. Query values that are not strings are form-encoded, and a `List<int>` body is sent as bytes.

### Added
- `JellyfinClient.withCancelToken()`, a view of the client whose calls one token cancels, and `JellyfinClient.close()`.
- `JellyfinRetryPolicy`: opt-in resend of `GET` and `HEAD` after a network failure, `502`, `503`, `504` or `429`, with backoff and `Retry-After`.
- `JellyfinException.isNetworkFailure`, `isTransient`, `isNotFound`, `isCancelled` and `retryAfter`.
- `requestStream()`, and `downloadToFile()` in the new `package:dart_jellyfin/io.dart`.
- Typed notification events: `JellyfinEvent` with `JellyfinUserDataChangedEvent`, `JellyfinLibraryChangedEvent`, `JellyfinSessionsEvent`, `JellyfinPlayEvent`, `JellyfinPlaystateEvent`, `JellyfinGeneralCommandEvent`, `JellyfinRefreshProgressEvent`, `JellyfinScheduledTasksInfoEvent`, `JellyfinScheduledTaskEndedEvent`, `JellyfinKeepAliveEvent` and `JellyfinUnknownEvent`, through `notification.event` or `stream.events()`.
- `audio.transcodedStreamUrl()`: a progressive transcode at a given bitrate, for downloads. `audio.directStreamUrl()` takes a `playSessionId`.
- `JellyfinLyricLine.cues`, `JellyfinLyrics.metadata`, `hasCues` and `toLrc(enhanced: true)`, for word-level lyrics.
- `JellyfinItem.people`, `recursiveItemCount`, `albumCount`, `songCount`, `artistCount`, `musicVideoCount`, `movieCount`, `seriesCount`, `episodeCount`, `trailerCount` and `programCount`.
- `JellyfinItem.normalizationGain`, `albumNormalizationGain`, `primaryImageTag`, `artworkItemId`, `artworkVersion`, `genreItems`, `albumArtistItems` and `playlistItemId`.
- `JellyfinItemsApi.browseFields`, a light field set for grids.
- `images.url()` takes `maxWidth`, `maxHeight`, `blur` and `backgroundColor`, and `images.fetch()` the same sizing parameters and a cancel token.
- `hls.audioVariantUrl()` and `audioMasterUrl()` take `segmentContainer`, `segmentLength`, `minSegments`, `enableAutoStreamCopy`, `allowAudioStreamCopy`, `audioSampleRate`, `maxAudioBitDepth` and `context`.
- `playback.start(method:)` and `playback.progress(method:, order:, repeat:)`, with `JellyfinPlayMethod`, `JellyfinPlaybackOrder` and `JellyfinRepeatMode`.
- `subtitles.streamWithTicksUrl(endPositionTicks:)`.
- `JellyfinPaging.pages()` and `items()`.

### Changed
- Large responses are decoded, inflated and parsed into models on a background isolate, above `jsonIsolateThreshold` (50 KB by default).
- `playlists.rename()`, `update()` and `delete()` wait until a second has passed since this client last changed that playlist's entries, because the server drops a rename sent right after.
- `musicGenres.list()` is deprecated in favour of `genres.list(parentId:)` with the music library, which returns the same ids. `musicGenres.byName()` is not deprecated, and `instantMix.fromMusicGenre()` points to it.
- `playback.start()` and `progress()` with `playMethod:`, `playbackOrder:` and `repeatMode:` strings are deprecated: use `method:`, `order:` and `repeat:`.
- `audio.lyricsRaw()` is deprecated: use `lyrics()` with `toLrc()` or `toPlainText()`.
- `liveTv.channels(searchTerm:)`, `tvShows.nextUp(disableFirstEpisode:)`, `videos.streamUrl(maxStreamingBitrate:)`, the video HLS builders' `maxStreamingBitrate` and `subtitles.streamWithTicksUrl(segmentLength:)` are deprecated and not sent: their routes do not read them.
- `isRetriable` is deprecated: use `isNetworkFailure`, or `isTransient` to include 5xx and 429.
- The integration stack runs Jellyfin `12.2`, and a contract test checks every request against its pinned API document.

### Fixed
- `subtitles.fetch()` and `fetchFromPosition()` read UTF-8 text as UTF-8: accented characters came back mangled.
- `DeviceId` is no longer sent on the legacy HLS segment URLs, which do not read it.
- A gzip body cut short fails instead of coming back short.

## [0.2.1] - 22-09-2026

### Changed
- The default transport decodes JSON responses of 50 KB or more on a background isolate (`JellyfinConnection.jsonIsolateThreshold`). A `Dio` you inject keeps its own transformer.

## [0.2.0] - 09-09-2026

For Jellyfin `12.0`.

### Breaking
- `library.criticReviews()`, `environment.networkShares()` and `liveTv.recordingGroup()` are gone: Jellyfin 12 removed their routes.
- `playback.legacyStart()`, `legacyProgress()` and `legacyStopped()` are gone: use `playback.start()`, `progress()` and `stopped()`.
- `JellyfinUser` no longer requires `hasPassword`, `hasConfiguredPassword` and `hasConfiguredEasyPassword`; they default to `false`.

### Added
- `library.collections(itemId:)`: the collections that include an item.
- `persons.list()` takes `startIndex`, `parentId`, `nameStartsWith`, `nameStartsWithOrGreater` and `nameLessThan`.

### Changed
- The routes Jellyfin 12 marks obsolete or hides are deprecated, each with its replacement: `trailers.list()`, `musicGenres.list()` and `byName()`, `instantMix.fromMusicGenre()`, `fromMusicGenreById()` and `fromArtistByName()`, `startup.configuration()`, `updateInitialConfiguration()`, `setRemoteAccess()` and `firstUserAlt()`, `liveTv.recordingGroups()` and `recordingsSeries()`, `hls.stopEncoding()` and `tmdb.clientConfiguration()`.
- `JellyfinUser.hasPassword`, `hasConfiguredPassword` and `hasConfiguredEasyPassword` are deprecated: Jellyfin 12 no longer fills them.
- `artists.list()`, `albumArtists()` and `byName()` are not deprecated: `/Persons` has no sort or genre filter to replace them.
- `items.list()` always sends `recursive` (default `true`).
- The integration stack runs Jellyfin `12.0`.

### Fixed
- Signed URLs and the notifications socket carry the token as `ApiKey`, not `api_key`, which Jellyfin 12 rejects by default.

## [0.1.1] - 11-08-2026

### Breaking
- `items.list()` takes `genreIds`, `artistIds` and `albumIds` as `List<String>` instead of a joined `String`.
- `items.list()` and `playlists.items()` no longer default `fields` to the music set: pass `fields: JellyfinItemsApi.musicFields`.
- `JellyfinItemsApiFieldsAdapter` is gone: use `JellyfinItemsApi.musicFields`.
- `tvShows.episodes()` takes `sortBy` as one `String?`: the endpoint sorts by a single column.
- `library.similarItems()` takes `excludeArtistIds` as `List<String>`.

### Added
- `items.list()` takes `excludeItemIds`, `albumArtistIds`, `contributingArtistIds`, `studioIds`, `personIds`, `tags`, `officialRatings`, `years`, `nameStartsWith`, `isFavorite`, `isPlayed`, `enableTotalRecordCount`, `genres`, `artists`, `albums` and `studios`.
- `genres.list()` and `musicGenres.list()` take `descending`.

### Changed
- A multi-value query parameter is sent as one parameter per value (`genreIds=a&genreIds=b`), the encoding every endpoint reads, also for values that contain a comma or a pipe.
- `items.count()` takes the same narrowing parameters as `items.list()`.
- `items.list()` sends a sort order only with a sort column.

### Fixed
- `artists.list()` and `albumArtists()` filter by more than one genre.
- `tvShows.episodes()` sorts.
- A filter value containing a comma or a pipe is no longer split.

## [0.1.0] - 30-06-2026

### Breaking
- `JellyfinDeviceProfile.directPlayProfiles` is a list of `JellyfinDirectPlayProfile`, each for audio or video.
- `images.userImageUrl()` and `splashscreenUrl()` take `tag` and `format` only.
- `mediaInfo.info()` takes only `itemId` and `userId`; use `postedInfo()` for full playback info.
- `liveTv.recordings()` drops `groupId`; `liveTv.recordingsSeries()` takes `channelId`, `status`, `isInProgress` and `seriesTimerId`.
- `liveTv.channels()` keeps the server's channel order by default.
- The `notify…` methods send `tmdbId`, `imdbId` and `tvdbId` the way the server reads them.
- `criticReviews()` returns typed results.
- `trailers.list()` drops `includeItemTypes`.
- Sign-in sends only the `Authorization: MediaBrowser` header.
- `notifications.connect()` returns a `Future` that completes once the socket is open, and a failed connection throws.

### Added
- `JellyfinDirectPlayProfile`, with `.audio` and `.video`.
- `JellyfinPlayCommand` constants for the remote-control play modes.

### Changed
- `artists.list()` and `albumArtists()` sort; `user.list()` filters hidden and disabled accounts.
- Every `userData.*` method takes an optional `userId`, and `markPlayed` a date.
- Image URLs take `fillWidth`, `fillHeight` and `format`, and draw watched-progress and unplayed-count overlays.
- `audio.universalStreamUrl()` takes audio-channel controls.
- Search hints include the album, and media streams have `isEmbeddedImage` and `isData`.
- `clientLog.upload()` returns the saved filename.
- `request()` and `requestBytes()` take a `CancelToken`; a cancelled request is `JellyfinErrorType.cancelled`.
- `JellyfinException` keeps the original stack trace.
- `JellyfinClient.fetchBytes` is deprecated: use `requestBytes`.

### Fixed
- `playlists.setUserAccess()` shares a playlist.
- `sessions.sendMessage()` sends the message.
- Image uploads are encoded the way the server reads them.
- `items.latest()` returns all recent items by default.
- "Has lyrics" is detected.
- Filtering artists by genre joins the ids with the right separator.
- `instantMix.fromMusicGenre()` handles names with special characters.
- `items.byId()` sends only the arguments the endpoint takes.
- Sign-in header values are escaped.
- `sessions.postCapabilities()` advertises real command names.
- `syncPlay.queue()` uses a valid default mode.
- `user.updatePassword()` changes another user's password.
- `hls.stopEncoding()` sends the session id.
- The trickplay playlist URL points at the right route.
- A body that cannot be decoded is a `parse` error.

## [0.0.2] - 25-05-2026

### Fixed
- General minor fixes.

## [0.0.1] - 25-05-2026

### Added
- Initial release, for Jellyfin `v10.11.9`.
- Sign-in by name and with Quick Connect.
- The `Authorization: MediaBrowser` header with the token and the device fields.
- `JellyfinException` with a semantic `JellyfinErrorType`.
- Music endpoints: user views, items by type, playlists, image URLs, audio streaming (universal, direct and HLS), lyrics, playback reporting, search and favourites.
- Typed models, each with a `raw` map.
