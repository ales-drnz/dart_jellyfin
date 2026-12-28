This page is about the server itself: checking that an address is right, showing what the server holds, and running it from your app if the user is an administrator. An app that only plays music or video needs the first section and little else.

## Checking an address

Before you ask for a password, find out whether there is a Jellyfin server at the address the user typed. This works without signing in:

```dart
try {
  jellyfin.connect(address);
  final server = await jellyfin.system.publicInfo();
  showSignIn('${server.serverName}, Jellyfin ${server.version}');
} on JellyfinException catch (e) {
  showError(switch (e) {
    _ when e.type == JellyfinErrorType.state =>
      'Start the address with http:// or https://',
    _ when e.isTransient => 'The server does not answer',
    _ => 'This is not a Jellyfin server',
  });
}
```

`server.id` stays the same when the address changes, so use it to recognise a server the user has already added.

When a yes or no is enough, `await jellyfin.system.ping()` returns `true` if a Jellyfin server answered. It never throws, and it is `false` when some other service is at that address.

### An address that redirects

A server behind a proxy often answers on `http` only to send its visitors to `https`. Calls that read follow the redirect, so `ping` is true, but signing in and every other call that sends something then fail. Ask where the answer came from, and connect there:

```dart
Future<void> followRedirect() async {
  const path = '/System/Info/Public';
  final answer = await jellyfin.get<Object?>(path);
  final landed = '${answer.finalUri}';
  final sameHost = answer.finalUri.host == answer.uri.host;
  if (sameHost && landed.endsWith(path)) {
    jellyfin.connect(landed.substring(0, landed.length - path.length));
  }
}
```

If the new address has another host name, this leaves the client where it is. Ask the user before you connect there, because the next call sends the token to it.

### What needs a user

What else you can ask depends on who is signed in:

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/system.svg" width="100%" alt="Three columns. Without a token: publicInfo, ping, utcTime, publicUsers and quickConnect.initiate. With a user token: info, endpointInfo, library.counts, sessions.list, quickConnect.authorize. With an admin token: storage, scheduledTasks, devices, activityLog, plugins"></picture>

## Showing what the server holds

```dart
final counts = await jellyfin.library.counts();
print('${counts.albumCount} albums, ${counts.songCount} tracks');
```

Pass `isFavorite: true` to count the favourites only.

## Local or remote

```dart
final endpoint = await jellyfin.system.endpointInfo();
final quality = endpoint.isInNetwork ? Quality.original : Quality.reduced;
```

`isInNetwork` tells you whether the server sees the request as coming from its own network.

## Comparing clocks

SyncPlay, the group playback of Jellyfin, gives its times on the clock of the server. To act on them, measure how far the clock of the device is from it:

```dart
Future<Duration> serverOffset() async {
  final sent = DateTime.now().toUtc();
  final clock = await jellyfin.system.utcTime();
  final arrived = DateTime.now().toUtc();

  final out = clock.requestReceptionTime!.difference(sent);
  final back = clock.responseTransmissionTime!.difference(arrived);
  return (out + back) ~/ 2;
}
```

Add the result to the time of the device to get the time of the server. The average of the two directions cancels the time spent travelling. A single answer can be delayed, so measure a few times and keep the middle value.

## Running the server

From here on, the signed-in user must be an administrator. For anyone else the server refuses, and you get an exception whose `isForbidden` is true.

### Scanning the library

```dart
await jellyfin.library.refresh();
```

The call returns at once, and the scan goes on in the background. It is one of the scheduled tasks of the server, which you can list, start and stop:

```dart
final tasks = await jellyfin.scheduledTasks.list();

for (final task in tasks.where((t) => t.isRunning)) {
  print('${task.name}: ${task.currentProgressPercentage?.round() ?? 0}%');
}

final scan = tasks.firstWhere((t) => t.key == 'RefreshLibrary');
await jellyfin.scheduledTasks.stop(taskId: scan.id);
```

Find a task by its `key`, because the name is meant for people to read. For a progress bar, let the server send you the changes. [Events and downloads](https://pub.dev/documentation/dart_jellyfin/latest/topics/Events%20and%20downloads-topic.html) shows how.

One task matters to music apps. "Audio Normalization" measures the loudness of the tracks and fills `normalizationGain`, in the libraries where that option is on.

### Devices and activity

```dart
final devices = await jellyfin.devices.list();

final log = await jellyfin.activityLog.entries(limit: 50);
for (final entry in log.items) {
  print('${entry.date}: ${entry.name}');
}
```

The first call lists the devices that have signed in. The second is the history the dashboard shows, such as who signed in and what they played. It takes filters, for example to show only what went wrong lately:

```dart
final problems = await jellyfin.activityLog.entries(
  minDate: DateTime.now().subtract(const Duration(days: 7)),
  severity: JellyfinLogLevel.error,
  sortBy: const [JellyfinActivitySortField.dateCreated],
  descending: true,
);
```

### Restarting

```dart
await jellyfin.system.restart();
```

The server is away for a while after this. Use `ping()` to find out when it is back. `shutdown()` turns it off, and your app cannot turn it on again.

### Everything else

The package covers the rest of the administration dashboard too. Each area has an object of its own on the client:

| To | Use |
| :--- | :--- |
| Change the settings of the server | `configuration` |
| Add libraries, rename them, choose their folders | `libraryStructure`, `environment` |
| Correct the metadata of an item | `items.updateMetadata()`, `itemLookup` |
| Choose other artwork | `remoteImage` |
| Install and set up plugins | `plugins`, `packages`, `dashboard` |
| See disk space and logs | `system.storage()`, `system.logs()` |
| Manage API keys and backups | `apiKey`, `backup` |
| Set up a new server | `startup` |
| Read the login message and the custom style | `branding` |
| Send the log of your app to the server | `clientLog` |

The last two work for any user. Every object is described in the [JellyfinClient](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinClient-class.html) reference.

## Lists for pickers

If your app lets the user choose a language, a country or a parental rating, take the choices from the server. It accepts only the values it knows.

```dart
final languages = await jellyfin.localization.cultures();
final countries = await jellyfin.localization.countries();
final ratings = await jellyfin.localization.parentalRatings();

for (final rating in ratings) {
  print('${rating.name} is stored as ${rating.value}');
}
```

Show the `name` of a rating, such as PG-13, and save its `value`. For a language or a country, show the `displayName`. `localization.options()` is a different list: the languages the dashboard itself can be shown in.
