The server can tell your app when something changes, so you do not have to ask again and again. The first part of this page shows how to listen to it. The second part, which does not depend on the first, is about downloading files to disk.

## Listening to the server

```dart
final messages = await jellyfin.notifications.connect();

messages.events().listen((event) {
  switch (event) {
    case JellyfinUserDataChangedEvent(:final changes):
      for (final change in changes) {
        updateHeart(change.itemId, isFavorite: change.isFavorite);
      }
    case JellyfinLibraryChangedEvent():
      reloadSoon(); // see below
    case _:
  }
}, onError: (Object e) {}, onDone: showOffline); // the connection is closed
```

Connect after the user has signed in.

The events are of different classes, and you handle those you need. Always end the `switch` with `case _:`, because a new version of the package can add a class.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/events.svg" width="100%" alt="Five message types on the left and their classes on the right: LibraryChanged, UserDataChanged, Play, SyncPlayCommand, and any unknown one as JellyfinUnknownEvent. Below, startSessions, startScheduledTasks and startActivityLog send frames only at changes"></picture>

To stop listening:

```dart
await jellyfin.notifications.close();
```

This ends the stream. Do it when the user signs out too, since `clearSession()` leaves the connection open.

### The events you may need

| Event | When it arrives |
| :--- | :--- |
| `JellyfinUserDataChangedEvent` | A favourite, a play count, a position or a rating of this user changed |
| `JellyfinLibraryChangedEvent` | Items were added, changed or removed. It can come half a minute after the change |
| `JellyfinPlayEvent`, `JellyfinPlaystateEvent`, `JellyfinGeneralCommandEvent` | Another device is controlling your app |
| `JellyfinSyncPlayCommandEvent`, `JellyfinSyncPlayGroupUpdateEvent` | Something happened in the SyncPlay group |
| `JellyfinRefreshProgressEvent` | A library is being scanned, with the percentage |
| `JellyfinTimerEvent` | A live TV recording was planned or cancelled |
| `JellyfinServerRestartingEvent`, `JellyfinServerShuttingDownEvent` | The server is about to go away |

The [JellyfinEvent](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinEvent-class.html) reference lists them all. A message that the package does not know arrives as `JellyfinUnknownEvent`, with its content in `raw`. [Sessions and SyncPlay](https://pub.dev/documentation/dart_jellyfin/latest/topics/Sessions%20and%20SyncPlay-topic.html) explains the events for remote control and groups.

### While a library is scanned

During a scan `JellyfinLibraryChangedEvent` comes every few seconds, then every half a minute, and one can name 2,000 items. Do not read the library at each of them. Wait until the server has been quiet for a moment:

```dart
Timer? quiet;

void reloadSoon() {
  quiet?.cancel();
  quiet = Timer(const Duration(seconds: 5), reloadLibrary);
}
```

To refresh only what changed, collect the ids in `itemsAdded` and `itemsUpdated`, and read them together with `items.byIds()`.

### Events you have to ask for

The server sends the list of sessions, the progress of its tasks and the activity log only to those who want them:

```dart
jellyfin.notifications.startSessions();

messages.events().listen((event) {
  if (event case JellyfinSessionsEvent(:final sessions)) {
    showPlaying(sessions.where((s) => s.nowPlayingItem != null));
  }
}, onError: (Object e) {}, onDone: showOffline);
```

When the user leaves that screen, call `stopSessions()` if `jellyfin.notifications.isConnected` is still true. `startScheduledTasks()` and `startActivityLog()` work in the same way, for an administrator.

## When the connection is lost

The package does not reconnect by itself. When the connection is lost, the stream of events ends, and it is up to you to connect again. If the server just went silent, the stream gives a `timeout` error first. The stream also ends when you call `close()` yourself.

Sometimes a connection dies without a sign, for instance when a phone changes network. The client notices, because it sends the server a short message every 30 seconds and expects an answer.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/socket.svg" width="100%" alt="You send a KeepAlive at 30, 60 and 90 s; the server answers the first and is lost at 32 s. A chart shows the seconds since the last frame: back to 0 at each frame, then up to idleTimeout, 60 s, where the stream gets a timeout error and ends"></picture>

This loop keeps your app connected for as long as the user is signed in:

```dart
Future<void> followServer() async {
  var wait = const Duration(seconds: 1);

  while (jellyfin.token != null) {
    try {
      await jellyfin.user.currentUser(); // throws if the token is no longer valid
      final messages = await jellyfin.notifications.connect();
      wait = const Duration(seconds: 1);

      unawaited(refreshScreen());
      await for (final event in messages.events()) {
        handleEvent(event);
      }
    } on JellyfinException catch (e) {
      // Signed out, a certificate that is not trusted, or a closed client.
      if (e.isCertificateError || !e.isTransient) rethrow;
    }
    await Future<void>.delayed(wait);
    if (wait < const Duration(minutes: 1)) wait *= 2;
  }
}
```

Three details make it work:

- What happened while you were away is not sent later. `refreshScreen` stands for your own code that reads again what the user is looking at. It should handle its own errors.
- The wait grows after each failure, up to about a minute, so a server that is off is not flooded with attempts.
- The call to `currentUser` finds out whether the user has to sign in again, and then the loop ends. `connect` alone is a weaker sign: a proxy that answers 403 looks like a refused token, and a browser does not say why a connection failed.

When the stream ended on its own, `jellyfin.notifications.closeCode` and `closeReason` say why, if the server gave a reason. The code is `1006` when the connection dropped without one.

If you use `startSessions()` or one of the others, call it again after each `connect()`.

### Changing how soon a loss is noticed

By default the stream ends after 60 seconds of silence. To know sooner, shorten both times. `idleTimeout` must be the longer one:

```dart
final messages = await jellyfin.notifications.connect(
  keepAliveInterval: const Duration(seconds: 10),
  idleTimeout: const Duration(seconds: 25),
);
```

## Downloading a file

`downloadToFile` writes a file to disk as it arrives, so even a long film takes little memory. It needs a second import, because browsers have no files to write to:

```dart
import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_jellyfin/io.dart';

Future<void> saveTrack(JellyfinItem track, String path) async {
  final (url, _) = jellyfin.audio.directStreamUrl(itemId: track.id);

  try {
    await jellyfin.downloadToFile(
      url,
      path,
      resume: true,
      onProgress: (received, total) {
        if (total != null) showProgress(received / total);
      },
      progressInterval: const Duration(milliseconds: 200),
    );
  } on JellyfinException catch (e) {
    if (!e.isCancelled) showError('The download failed');
  }
}
```

The file appears at `path` only when it is complete. Until then the data is in a temporary file next to it, so your app never mistakes half a track for a whole one. If there was a file at `path` already, it stays until the new one is ready.

This downloads the original file. For the extension of its name, read `track.mediaSources.first.container`, such as `m4a` or `flac`. The track must come from a call with `fields: JellyfinItemsApi.musicFields`. The `container` of the track itself can be a list, such as `mov,mp4,m4a,3gp,3g2,mj2`.

For a smaller copy, use a URL from `transcodedStreamUrl`, which [Audio streaming and HLS](https://pub.dev/documentation/dart_jellyfin/latest/topics/Audio%20streaming%20and%20HLS-topic.html) explains.

`onProgress` is called for every piece of data that arrives, which can be hundreds of times a second. `progressInterval` keeps your interface from redrawing that often. `total` is `null` when the server does not say how large the file is.

### Resuming

Without `resume`, a download that fails or is cancelled leaves nothing behind, and the next one starts from the beginning. With `resume: true`, if the connection drops or you cancel, the part that arrived is kept in `<path>.part`, and the next call with the same path goes on from there. If the server answers with an error, that part is deleted.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/download.svg" width="100%" alt="One bar of 40 MB: a first call with resume leaves track.flac.part when the connection drops at 17.6 MB, the second asks for the rest with Range: bytes=17600000-. 206 adds the rest, 200 writes from 0, 416 starts over, 404 deletes the part and throws"></picture>

The client checks that the file on the server is still the same, and starts again if it is not. Do not run two resumable downloads to the same path at once.

### Pausing and cancelling

```dart
final token = JellyfinCancelToken();

final download = jellyfin.downloadToFile(
  url,
  path,
  resume: true,
  cancelToken: token,
);

// When the user taps pause:
token.cancel();
```

`download` then ends with an exception whose `isCancelled` is true. To go on, call `downloadToFile` again with a new token. If the user gives up instead, delete what was kept, which is `<path>.part` and the small `<path>.part.validator` beside it.
