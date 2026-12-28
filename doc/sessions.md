Every device signed in to a Jellyfin server has a session. Through the sessions your app can show what is playing around the house, control another device, or let other devices control it. The last part covers SyncPlay, which keeps several devices playing the same thing together.

## Seeing what is playing

```dart
final sessions = await jellyfin.sessions.list(activeWithinSeconds: 300);

for (final session in sessions) {
  final item = session.nowPlayingItem;
  if (item != null) {
    print('${session.userName} is playing ${item.name} on ${session.deviceName}');
  }
}
```

`activeWithinSeconds` leaves out the devices that have been silent for longer, here for five minutes. A session shows what is playing only if its app reports it. [Playback negotiation and reporting](https://pub.dev/documentation/dart_jellyfin/latest/topics/Playback%20negotiation%20and%20reporting-topic.html) explains how yours can do that.

To keep the list up to date, let the server send it to you each time something changes. [Events and downloads](https://pub.dev/documentation/dart_jellyfin/latest/topics/Events%20and%20downloads-topic.html) shows how.

## Playing on another device

First find the devices that the user may control. Your own app can be among them, so leave it out:

```dart
final sessions = await jellyfin.sessions.list(
  controllableByUserId: jellyfin.userId,
  activeWithinSeconds: 300,
);

final targets = [
  for (final session in sessions)
    if (session.supportsMediaControl &&
        session.deviceId != jellyfin.credentials.deviceId)
      session,
];
```

When the user picks one, send it the items to play:

```dart
await jellyfin.sessions.play(
  sessionId: target.id,
  itemIds: [for (final track in tracks) track.id],
);
```

The other device gets the ids and fetches the music itself, so your app can close without stopping it.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/cast.svg" width="100%" alt="Messages between your app, the server and a TV. The TV connects its socket and posts its capabilities; your app lists the sessions, calls play and sendPlaystateCommand; the server passes them on as JellyfinPlayEvent and JellyfinPlaystateEvent"></picture>

For a film, `audioStreamIndex` and `subtitleStreamIndex` choose the language and the subtitles.

By default the new items replace the queue of the other device. Pass a `playCommand` to add them to it instead:

```dart
await jellyfin.sessions.play(
  sessionId: target.id,
  itemIds: [track.id],
  playCommand: JellyfinPlayCommand.playNext,
);
```

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/playcmd.svg" width="100%" alt="The queue A B C D with B playing. With X and Y, playNow leaves X Y, playNext gives A B X Y C D, playLast gives A B C D X Y. playInstantMix starts a mix seeded from X and Y, playShuffle plays them shuffled. playNow is the default"></picture>

### Pausing, skipping and seeking

```dart
await jellyfin.sessions.sendPlaystateCommand(
  sessionId: target.id,
  command: JellyfinPlaystateCommand.pause,
);

await jellyfin.sessions.sendPlaystateCommand(
  sessionId: target.id,
  command: JellyfinPlaystateCommand.seek,
  seekPositionTicks: const Duration(minutes: 2).inMicroseconds * 10,
);
```

Jellyfin measures time in ticks, and one microsecond is ten ticks. That is where the `* 10` comes from.

### Volume and messages

Commands that are not about playback go through `sendCommand`, or through `sendFullCommand` when they need a value. The values are always text:

```dart
await jellyfin.sessions.sendCommand(
  sessionId: target.id,
  command: JellyfinGeneralCommand.toggleMute,
);

await jellyfin.sessions.sendFullCommand(
  sessionId: target.id,
  name: JellyfinGeneralCommand.setVolume,
  arguments: {'Volume': '40'},
);

await jellyfin.sessions.sendMessage(
  sessionId: target.id,
  text: 'Dinner is ready',
  timeoutMs: 5000,
);
```

A device understands only some commands. `target.supportedCommands` lists them, so you can hide the volume slider for a device that has none.

The [JellyfinSessionsApi](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinSessionsApi-class.html) reference has the remaining calls, such as opening the page of an item on the other device.

## Letting other devices control your app

Two things are needed. Your app must be connected to the events of the server, because that is how commands arrive, and it must say what it can do:

```dart
final messages = await jellyfin.notifications.connect();

final subscription = messages.events().listen((event) {
  switch (event) {
    case JellyfinPlayEvent(:final itemIds, :final playCommand):
      playItems(itemIds, playCommand);
    case JellyfinPlaystateEvent(command: JellyfinPlaystateCommand.pause):
      player.pause();
    case JellyfinPlaystateEvent(command: JellyfinPlaystateCommand.unpause):
      player.play();
    case JellyfinPlaystateEvent(
        command: JellyfinPlaystateCommand.seek,
        :final seekPosition?,
      ):
      player.seek(seekPosition);
    case JellyfinGeneralCommandEvent(
        name: JellyfinGeneralCommand.setVolume,
        :final arguments,
      ):
      player.setVolume(double.tryParse(arguments['Volume'] ?? '') ?? 100);
    case _: // also handle playPause, stop, nextTrack and previousTrack
  }
}, onError: (Object e) {}, onDone: showOffline);

await jellyfin.sessions.postCapabilities(
  supportedCommands: const [
    'Play',
    'PlayState',
    JellyfinGeneralCommand.setVolume,
  ],
  supportsMediaControl: true,
);
```

Your app now appears in the "play on" menu of the other Jellyfin apps. `PlayState` stands for pause, seek, skip and the other playback commands. List only what you handle, since other apps use the list to decide which buttons to show.

The app is announced as a player of audio. If it plays video too, pass `playableMediaTypes` with both. The connection can drop, and [Events and downloads](https://pub.dev/documentation/dart_jellyfin/latest/topics/Events%20and%20downloads-topic.html) shows how to open it again.

## Playing together with SyncPlay

In a SyncPlay group everyone hears or sees the same thing at the same moment, and a pause stops it for all. The server keeps the queue of the group and tells each device what to do and when. Your app does the playing.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/syncplay.svg" width="100%" alt="Six steps, from createGroup, setNewQueue, buffering, ready and unpause to the command event. Below, a time line: the command leaves the server at emittedAt, reaches phone, laptop and TV after different delays, each waits, and all three start to play at when"></picture>

### Creating and joining a group

Connect to the events first, because everything the group does arrives there. Then:

```dart
final groups = await jellyfin.syncPlay.list();

if (groups.isEmpty) {
  await jellyfin.syncPlay.createGroup(groupName: 'Friday film');
} else {
  await jellyfin.syncPlay.joinGroup(groupId: groups.first.id);
}
```

An administrator can keep a user out of SyncPlay. These calls then throw an exception whose `isAuthError` is true.

One member chooses what to play:

```dart
await jellyfin.syncPlay.setNewQueue(
  playingQueue: [film.id],
  playingItemPosition: 0,
);
```

### Following the group

```dart
void onGroupEvent(JellyfinEvent event) {
  switch (event) {
    case JellyfinSyncPlayGroupUpdateEvent(updateType: 'PlayQueue', :final data):
      loadCurrent(data);
    case JellyfinSyncPlayGroupUpdateEvent(updateType: 'UserJoined', :final userName):
      showMessage('$userName joined');
    case JellyfinSyncPlayCommandEvent(:final command, when: final at?, :final position):
      schedule(command, at: at, position: position);
    case _:
  }
}
```

`PlayQueue` arrives when the queue or the current item changes. If only the queue changed, go on playing. Otherwise load the current item without starting it, and tell the server when it is ready:

```dart
Future<void> loadCurrent(Object? data) async {
  if (data case {
    'Reason': 'Queue' || 'QueueNext' || 'MoveItem' || 'RepeatMode' || 'ShuffleMode',
  }) {
    return; // the same item goes on
  }
  if (data case {
    'Playlist': final List<Object?> queue,
    'PlayingItemIndex': final int index,
    'StartPositionTicks': final int start,
  } when index >= 0) {
    final entry = queue[index]! as Map<String, Object?>;
    await player.load(entry['ItemId']! as String, startTicks: start);
    await jellyfin.syncPlay.ready(
      playlistItemId: entry['PlaylistItemId']! as String,
      positionTicks: start,
      isPlaying: false,
    );
  }
}
```

Each entry of the queue has a `PlaylistItemId` of its own, because the same item can be there twice. Keep it: `nextItem`, `setPlaylistItem` and `removeFromPlaylist` need it as well. If playback stops later because the network is slow, call `buffering`, and `ready` again once it can go on.

The command event says when to act. That time is on the clock of the server, which may differ from the clock of the device. [System](https://pub.dev/documentation/dart_jellyfin/latest/topics/System-topic.html) shows how to measure the difference.

### Controlling the group

```dart
await jellyfin.syncPlay.pause();
await jellyfin.syncPlay.unpause();
await jellyfin.syncPlay.seek(
  positionTicks: const Duration(minutes: 2).inMicroseconds * 10,
);
await jellyfin.syncPlay.leaveGroup();
```

When the user taps pause, call `syncPlay.pause()` and leave your player alone. The command comes back to you as an event, like it does to everyone else, and all the players stop together.

The queue can also be extended, reordered, repeated and shuffled. The [JellyfinSyncPlayApi](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinSyncPlayApi-class.html) reference has those calls.
