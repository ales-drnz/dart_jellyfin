This page covers the parts of a video app that go beyond listing a library: the seasons of a series, the next episode to watch, suggested films, and live television with its guide and recordings. For playing what you find, see [Playback negotiation and reporting](https://pub.dev/documentation/dart_jellyfin/latest/topics/Playback%20negotiation%20and%20reporting-topic.html) and [Video and subtitles](https://pub.dev/documentation/dart_jellyfin/latest/topics/Video%20and%20subtitles-topic.html).

## Seasons and episodes

```dart
final seasons = await jellyfin.tvShows.seasons(seriesId: series.id);

final episodes = await jellyfin.tvShows.episodes(
  seriesId: series.id,
  seasonId: seasons.items.first.id,
  fields: const [JellyfinItemField.overview],
);

for (final episode in episodes.items) {
  print('${episode.indexNumber}. ${episode.name}');
}
```

The specials are a season as well, and its `indexNumber` is 0. Pass `isSpecialSeason: false` to leave them out.

The server leaves the plot out of a list unless you ask for it. That is what `fields` does here.

If you know the number of the season and not its id, pass `season: 2` in place of `seasonId`.

## What to watch next

Most video apps open with two rows: what the user has left halfway, and the next episode of each series they follow.

```dart
final halfway = await jellyfin.items.resume(
  mediaTypes: const [JellyfinMediaType.video],
  limit: 12,
);

final nextUp = await jellyfin.tvShows.nextUp(
  limit: 12,
  enableResumable: false,
);
```

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/tv.svg" width="100%" alt="An example season of six episodes: 1 and 2 are watched, 3 is paused in the middle. items.resume lists episode 3, tvShows.nextUp says what to watch next, tvShows.upcoming what has a premiere date in the future. nextUp has enableResumable true by default"></picture>

By default `nextUp` includes episodes that are only half watched. With both rows on one screen the same episode would appear twice, so the example turns that off.

A series that the user gave up on years ago stays in the row. To show only those watched lately, give a date:

```dart
final cutoff = DateTime.now().toUtc().subtract(const Duration(days: 365));

final nextUp = await jellyfin.tvShows.nextUp(
  nextUpDateCutoff: cutoff.toIso8601String(),
);
```

`nextUp(seriesId: series.id)` finds the next episode of a single series, for a play button on its page. For a calendar, `tvShows.upcoming()` lists the episodes that have not aired yet.

## Suggested films

```dart
final rows = await jellyfin.movies.recommendations(itemLimit: 12);

for (final row in rows) {
  showRow(title: titleOf(row), films: row.items);
}

String titleOf(JellyfinMovieRecommendation row) {
  final name = row.baselineItemName;
  return switch (row.recommendationType) {
    'SimilarToRecentlyPlayed' => 'Because you watched $name',
    'SimilarToLikedItem' => 'Because you liked $name',
    'HasDirectorFromRecentlyPlayed' || 'HasLikedDirector' => 'Directed by $name',
    'HasActorFromRecentlyPlayed' || 'HasLikedActor' => 'With $name',
    _ => 'You may like',
  };
}
```

The server chooses the films from what the user has watched and liked, and says why it chose each row. The words are up to you, so you can translate them.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/movies.svg" width="100%" alt="An example answer of movies.recommendations: five rows of three to eight movies, each with its reason, such as SimilarToRecentlyPlayed or HasLikedDirector. Without categoryLimit there are at most 5 rows, without itemLimit at most 8 movies a row"></picture>

## Live television

These calls need a server with a tuner or an IPTV source, and a user who is allowed to watch live television. Recording is a permission of its own. When one is missing, you get an exception whose `isAuthError` is true.

The times of a programme have no field of their own in `JellyfinItem`, so you have to read them from `raw`, the answer as the server sent it. Turn it on once, before the first of these calls:

```dart
JellyfinClient.keepRaw = true;
```

It makes every item take more memory. [Raw requests](https://pub.dev/documentation/dart_jellyfin/latest/topics/Raw%20requests-topic.html) explains when that matters.

### Channels

```dart
final channels = await jellyfin.liveTv.channels(type: 'TV');

for (final channel in channels.items) {
  final now = channel.raw?['CurrentProgram'];
  final title = now is Map<String, Object?> ? now['Name'] : null;
  print('${channel.name}: ${title ?? 'no information'}');
}
```

Pass `type: 'Radio'` for radio stations. The server cannot search the channels by name, so filter the list in your app.

### The guide

```dart
final from = DateTime.now().toUtc();
final to = from.add(const Duration(hours: 6));

final guide = await jellyfin.liveTv.programs(
  channelIds: [for (final channel in visibleChannels) channel.id],
  minEndDate: from.toIso8601String(),
  maxStartDate: to.toIso8601String(),
);

for (final programme in guide.items) {
  final start = DateTime.parse(programme.raw!['StartDate']! as String);
  print('${start.toLocal()} ${programme.name}');
}
```

Ask for the channels and hours that are on screen, because a whole guide is large. The example limits the end of the programmes rather than the start, so that the one on now is included. `raw` also has `EndDate` and `ChannelId`, which you need to place each one in a grid.

For a row such as "On now", `recommendedPrograms(isMovie: true)` picks from what is being broadcast.

### Recording

To record a programme, ask the server for its defaults, change what you want, and send them back:

```dart
final defaults = await jellyfin.liveTv.defaultTimer(programId: programme.id);

await jellyfin.liveTv.createTimer(
  body: {
    ...defaults.raw,
    'PrePaddingSeconds': 60,
    'PostPaddingSeconds': 300,
  },
);
```

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/livetv.svg" width="100%" alt="Four calls in order with the permission each needs: channels, programs, createTimer, the only one with LiveTvManagement, and recordings. On an axis in minutes, a program from 20:00 to 21:00 is recorded from 19:59 to 21:05 with paddings of 60 and 300 s"></picture>

To record every episode of a series, send the same defaults to `createSeriesTimer`. Here only new episodes are kept:

```dart
await jellyfin.liveTv.createSeriesTimer(
  body: {...defaults.raw, 'RecordNewOnly': true},
);
```

Jellyfin calls a planned recording a timer. List them and cancel them like this:

```dart
final planned = await jellyfin.liveTv.timers();
await jellyfin.liveTv.deleteTimer(timerId: planned.items.first.id);
```

To change one, read it, edit it and send it back:

```dart
final timer = await jellyfin.liveTv.timer(timerId: planned.items.first.id);
if (timer != null) {
  await jellyfin.liveTv.updateTimer(
    timerId: timer.id,
    body: {...?timer.raw, 'PostPaddingSeconds': 600},
  );
}
```

For the rules that record a series, there are `seriesTimers`, `seriesTimer`, `updateSeriesTimer` and `deleteSeriesTimer`.

### Watching the recordings

```dart
final recordings = await jellyfin.liveTv.recordings(isInProgress: false);
```

A finished recording is an item like any other, and you play it as you play a film. To watch one that is still being recorded, use `liveRecordingStreamUrl`. `deleteRecording` removes a recording.

Setting up tuners and guide providers is the work of an administrator. Those calls are in the [JellyfinLiveTvApi](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinLiveTvApi-class.html) reference.
