<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/banner.svg" width="100%" alt="dart_jellyfin. Jellyfin client for Dart and Flutter."></picture>

<p>
<a href="https://pub.dev/packages/dart_jellyfin"><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/badge_pub.svg" width="92" alt="pub 0.5.4"></picture></a>
<a href="https://api.jellyfin.org"><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/badge_engine.svg" width="106" alt="Jellyfin 12.4"></picture></a>
<a href="https://pub.dev/packages/dart_jellyfin/license"><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/badge_license.svg" width="120" alt="BSD-3-Clause"></picture></a>
<a href="https://github.com/ales-drnz/dart_jellyfin"><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/badge_stars.svg" width="64" alt="Star"></picture></a>
<a href="https://discord.gg/g2Qf4Mq9MP"><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/badge_discord.svg" width="86" alt="Discord"></picture></a>
<a href="https://www.patreon.com/cw/ales_drnz"><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/badge_patreon.svg" width="86" alt="Patreon"></picture></a>
<a href="https://www.buymeacoffee.com/ales.drnz"><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/badge_coffee.svg" width="136" alt="Buy Me a Coffee"></picture></a>
</p>

A typed Jellyfin client in plain Dart. It covers libraries, playlists, lyrics, streaming, playback reporting, remote control and SyncPlay, and runs on every platform, the web included. It builds the stream URLs and leaves playback to your audio engine, such as [mpv_audio_kit](https://pub.dev/packages/mpv_audio_kit).

<p><a href="#documentation"><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/link_guides.svg" width="114" alt="Guides"></picture></a><a href="https://pub.dev/documentation/dart_jellyfin/latest/"><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/link_api.svg" width="160" alt="API reference"></picture></a><a href="https://pub.dev/packages/dart_jellyfin/changelog"><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/link_changelog.svg" width="140" alt="Changelog"></picture></a></p>

```sh
dart pub add dart_jellyfin
```

```dart
final tracks = await jellyfin.items.list(
  includeItemTypes: [.audio],
  limit: 50,
);
final (url, _) = jellyfin.audio.directStreamUrl(itemId: tracks.items.first.id);
```

---

## Features

<table>
<tr>
<td width="50%" valign="top">
<h3><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/icon_1.svg" width="28" align="absmiddle" alt=""></picture> Password or Quick Connect</h3>
<p><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/feature_1.svg" width="100%" alt="Two ways to a session: authenticateByName with a user name and password, or Quick Connect, with a code to show, a state asked until another device approves, and the token. Both end in setSession"></picture></p>
<p><code>authenticateByName</code>, or a Quick Connect code that the user approves on a device already signed in.</p>
</td>
<td width="50%" valign="top">
<h3><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/icon_2.svg" width="28" align="absmiddle" alt=""></picture> Typed queries</h3>
<p><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/feature_2.svg" width="100%" alt="items.list takes typed kinds, filters, sort keys and fields, with 37 kinds, 9 filters, 30 sort keys and 49 fields to choose from, and gives a JellyfinQueryResult of JellyfinItem"></picture></p>
<p><code>items.list</code> takes constants for the kinds, filters, sort keys and fields, and returns a page of <code>JellyfinItem</code>.</p>
</td>
</tr>
<tr></tr>
<tr>
<td width="50%" valign="top">
<h3><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/icon_3.svg" width="28" align="absmiddle" alt=""></picture> Direct, transcoded or HLS</h3>
<p><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/feature_3.svg" width="100%" alt="Four calls that build a URL: directStreamUrl for the original file, transcodedStreamUrl with the codec you ask for, universalStreamUrl where the server decides, and audioMasterUrl for HLS"></picture></p>
<p>Each call builds a URL for your player: the original file, a codec you choose, or what the server decides.</p>
</td>
<td width="50%" valign="top">
<h3><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/icon_4.svg" width="28" align="absmiddle" alt=""></picture> Lyrics by line or by word</h3>
<p><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/feature_4.svg" width="100%" alt="A waveform from 12 to 13.1 seconds with the words under it: Hello until 12.40, world until 13.10, and the playhead between them. The same line exported as enhanced LRC, with a time for each word, and as LRC"></picture></p>
<p><code>audio.lyrics</code> gives the time of each line, and of each word when there are cues, with export to LRC.</p>
</td>
</tr>
<tr></tr>
<tr>
<td width="50%" valign="top">
<h3><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/icon_5.svg" width="28" align="absmiddle" alt=""></picture> Playback reports</h3>
<p><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/feature_5.svg" width="100%" alt="The position of a track over a minute with a pause from 24 to 36 seconds. Reports are points on the line: start at 0, progress every ten seconds and at once at pause and resume, stopped at 60"></picture></p>
<p><code>start</code>, <code>progress</code> and <code>stopped</code> tell the server what plays and where, for the active session and the resume point.</p>
</td>
<td width="50%" valign="top">
<h3><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/icon_6.svg" width="28" align="absmiddle" alt=""></picture> SyncPlay and remote control</h3>
<p><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/feature_6.svg" width="100%" alt="A SyncPlay command leaves the server at emittedAt and reaches three devices after different times. Each waits, and all start at when, on the clock of the server. sessions.play and sendPlaystateCommand control one device"></picture></p>
<p>Members of a group act at the same server time. <code>sessions</code> plays on one other device, or controls it.</p>
</td>
</tr>
</table>

---

## Install

```yaml
dependencies:
  dart_jellyfin: ^0.5.4
```

Needs Dart 3.10 or later, and a Jellyfin server from 12.0 on. It has no native code. Android needs the `INTERNET` permission, iOS `NSLocalNetworkUsageDescription` in `Info.plist`, and macOS the `com.apple.security.network.client` entitlement. An Android app that targets SDK 37 also asks the user for `ACCESS_LOCAL_NETWORK`, as [Client and sign-in](https://pub.dev/documentation/dart_jellyfin/latest/topics/Client%20and%20sign-in-topic.html) explains.

---

## Quick start

```dart
final jellyfin = JellyfinClient(
  baseUrl: 'https://jellyfin.example.com',
  credentials: const JellyfinCredentials(
    client: 'MyApp',
    device: 'iPhone',
    deviceId: 'PUT-YOUR-UUID-HERE', // stable per install
    version: '1.0.0',
  ),
);
final auth = await jellyfin.user.authenticateByName(
  username: 'me',
  password: 'secret',
);
jellyfin.setSession(token: auth.accessToken, userId: auth.user.id);

final views = await jellyfin.library.userViews();
print(views.map((view) => view.name));

jellyfin.close(); // when you are done with the server
```

The client saves nothing. Keep the token and the user id somewhere safe, and give them back when the app starts again:

```dart
jellyfin.setSession(token: savedToken, userId: savedUserId);
```

The client holds your app, the server and the user. Each part of the server is a group on it, such as `jellyfin.items` or `jellyfin.audio`.

---

## Working with the client

### <picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/title_key.svg" width="28" align="absmiddle" alt=""></picture> Quick Connect

```dart
final init = await jellyfin.quickConnect.initiate();
showCode(init.code); // the user enters it on a device already signed in

while (!(await jellyfin.quickConnect.state(secret: init.secret)).authenticated) {
  await Future<void>.delayed(const Duration(seconds: 2));
}
final auth =
    await jellyfin.user.authenticateWithQuickConnect(secret: init.secret);
jellyfin.setSession(token: auth.accessToken, userId: auth.user.id);
```

See [Client and sign-in](https://pub.dev/documentation/dart_jellyfin/latest/topics/Client%20and%20sign-in-topic.html) for the session and for your own HTTP client.

### <picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/title_library_music.svg" width="28" align="absmiddle" alt=""></picture> Browsing a library

```dart
final page = await jellyfin.items.list(
  parentId: music.id,
  includeItemTypes: const [JellyfinItemKind.musicAlbum],
  sortBy: const [JellyfinSortField.sortName],
  limit: 50,
);
print('${page.items.length} of ${page.totalRecordCount}');
```

See [Library](https://pub.dev/documentation/dart_jellyfin/latest/topics/Library-topic.html) for the typed filters, and for artists, genres and collections.

### <picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/title_play_arrow.svg" width="28" align="absmiddle" alt=""></picture> Streaming a track

```dart
final url = jellyfin.audio.universalStreamUrl(
  itemId: track.id,
  maxStreamingBitrate: 320000,
  audioCodec: 'aac',
  playSessionId: sessionId, // one per playback
);
```

The URL carries the token, so the engine needs no header. Keep it out of your logs. See [Audio streaming and HLS](https://pub.dev/documentation/dart_jellyfin/latest/topics/Audio%20streaming%20and%20HLS-topic.html).

### <picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/title_history.svg" width="28" align="absmiddle" alt=""></picture> Reporting a play

```dart
await jellyfin.playback.start(itemId: track.id, playSessionId: sessionId);

await jellyfin.playback.progress(
  itemId: track.id,
  position: player.position,
  isPaused: !player.isPlaying,
  playSessionId: sessionId,
);
```

Send `progress()` about every 10 seconds and on every change of state, and `stopped()` at the end. See [Playback negotiation and reporting](https://pub.dev/documentation/dart_jellyfin/latest/topics/Playback%20negotiation%20and%20reporting-topic.html).

### <picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/title_lyrics.svg" width="28" align="absmiddle" alt=""></picture> Lyrics

```dart
final lyrics = await jellyfin.audio.lyrics(itemId: track.id);
if (lyrics != null && lyrics.isSynced) print(lyrics.toLrc());
```

`toLrc(enhanced: true)` also writes the time of each word. See [Search and lyrics](https://pub.dev/documentation/dart_jellyfin/latest/topics/Search%20and%20lyrics-topic.html).

### <picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/title_bolt.svg" width="28" align="absmiddle" alt=""></picture> Live events

```dart
final messages = await jellyfin.notifications.connect();
messages.events().listen((event) {
  if (event case JellyfinUserDataChangedEvent(:final changes)) refresh(changes);
}, onError: (Object e) {}, onDone: showOffline); // the connection is closed
```

See [Events and downloads](https://pub.dev/documentation/dart_jellyfin/latest/topics/Events%20and%20downloads-topic.html).

### <picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/title_cancel.svg" width="28" align="absmiddle" alt=""></picture> Errors and cancellation

```dart
final token = JellyfinCancelToken();
try {
  await jellyfin.withCancelToken(token).items.list(parentId: music.id);
} on JellyfinException catch (e) {
  if (e.isCancelled) return;
  if (e.isSessionRefused) return signInAgain();
  if (e.isTransient) return tryLater(e.retryAfter);
  rethrow;
}
```

Retries are off by default, and a `JellyfinRetryPolicy` turns them on. See [Errors and paging](https://pub.dev/documentation/dart_jellyfin/latest/topics/Errors%20and%20paging-topic.html).

---

## How it works

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/architecture.svg" width="100%" alt="JellyfinClient sends each request through one connection: join, retry if you allow it, send. Answers of 50 KB or more become typed models on a background isolate, smaller ones on yours. Events come on a WebSocket of their own"></picture>

Answers of 50 KB or more are decoded and turned into objects on a background isolate. On the web, which has no isolates, the work runs in place.

---

## Limits

- No playback and no cache: the client returns URLs and typed answers.
- `downloadToFile()`, in `io.dart`, is not there on the web. See [In a browser](https://pub.dev/documentation/dart_jellyfin/latest/topics/In%20a%20browser-topic.html).

---

## Documentation

The guides:

- [Client and sign-in](https://pub.dev/documentation/dart_jellyfin/latest/topics/Client%20and%20sign-in-topic.html): creating the client, credentials, the session, the HTTP stack, passwords, Quick Connect and users
- [System](https://pub.dev/documentation/dart_jellyfin/latest/topics/System-topic.html): server info, counts, the clock, administration and localization
- [Library](https://pub.dev/documentation/dart_jellyfin/latest/topics/Library-topic.html): libraries, items, typed kinds, fields and filters, artists, genres, people, facets, collections and channels
- [Playlists](https://pub.dev/documentation/dart_jellyfin/latest/topics/Playlists-topic.html): creating, editing, reordering and sharing playlists
- [Search and lyrics](https://pub.dev/documentation/dart_jellyfin/latest/topics/Search%20and%20lyrics-topic.html): search hints, suggestions, instant mixes and lyrics
- [Audio streaming and HLS](https://pub.dev/documentation/dart_jellyfin/latest/topics/Audio%20streaming%20and%20HLS-topic.html): universal, direct and transcoded URLs, and the HLS playlists
- [Playback negotiation and reporting](https://pub.dev/documentation/dart_jellyfin/latest/topics/Playback%20negotiation%20and%20reporting-topic.html): playback info, device profiles, live streams, the bitrate probe and play reports
- [Sessions and SyncPlay](https://pub.dev/documentation/dart_jellyfin/latest/topics/Sessions%20and%20SyncPlay-topic.html): sessions, cast targets, remote control and SyncPlay groups
- [User data and images](https://pub.dev/documentation/dart_jellyfin/latest/topics/User%20data%20and%20images-topic.html): favourites, played state, ratings, images and display preferences
- [Video and subtitles](https://pub.dev/documentation/dart_jellyfin/latest/topics/Video%20and%20subtitles-topic.html): video URLs, direct play or transcoding, subtitles, trickplay and media segments
- [TV, movies and live TV](https://pub.dev/documentation/dart_jellyfin/latest/topics/TV,%20movies%20and%20live%20TV-topic.html): seasons, episodes, next up, recommendations, trailers, channels, recordings and timers
- [Errors and paging](https://pub.dev/documentation/dart_jellyfin/latest/topics/Errors%20and%20paging-topic.html): exceptions, classifying a failure, cancellation, retries and paging
- [Events and downloads](https://pub.dev/documentation/dart_jellyfin/latest/topics/Events%20and%20downloads-topic.html): notifications, typed events and downloads to a file
- [In a browser](https://pub.dev/documentation/dart_jellyfin/latest/topics/In%20a%20browser-topic.html): CORS, errors, redirects and saving files on the web
- [Raw requests](https://pub.dev/documentation/dart_jellyfin/latest/topics/Raw%20requests-topic.html): `request()`, `requestBytes()` and `requestStream()`

And also:

- [API reference](https://pub.dev/documentation/dart_jellyfin/latest/): every class and method
- [Example](https://pub.dev/packages/dart_jellyfin/example)
- [CHANGELOG](https://pub.dev/packages/dart_jellyfin/changelog) and [MIGRATION](https://github.com/ales-drnz/dart_jellyfin/blob/main/MIGRATION.md)

---

## The ecosystem

The four packages share one style and work on their own. Together they take a track from a server to the speaker.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/ecosystem.svg" width="100%" alt="dart_jellyfin and dart_plex give the URLs of the music on a Jellyfin or Plex server, dart_smb2 the files on a NAS or a PC. mpv_audio_kit plays them on phones, computers, TVs, watches and the web"></picture>

---

## Star history

<a href="https://star-history.com/#ales-drnz/mpv_audio_kit&ales-drnz/dart_smb2&ales-drnz/dart_jellyfin&ales-drnz/dart_plex&Date"><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/stars.svg" width="100%" alt="GitHub stars on 2026-12-27: mpv_audio_kit 50, dart_smb2 10, dart_jellyfin 2, dart_plex 1"></picture></a>

---

## License

BSD-3-Clause.

Jellyfin is a trademark of the Jellyfin project. dart_jellyfin is not affiliated with it.

If these packages help you, you can support the work on [Patreon](https://www.patreon.com/cw/ales_drnz) or [Buy Me a Coffee](https://www.buymeacoffee.com/ales.drnz).

<p><a href="https://ales-drnz.com"><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/foot_author.svg" width="50%" alt="Alessandro Di Ronza"></picture></a><a href="https://claude.com/claude-code"><picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/foot_claude.svg" width="50%" alt="Made with Claude"></picture></a></p>
