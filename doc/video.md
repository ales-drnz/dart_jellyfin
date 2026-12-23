This page takes you from a film or an episode to a picture on the screen, then adds subtitles, thumbnails for the seek bar and a button to skip the intro. It covers what the server gives you. Showing the video is up to your player.

## Playing a video

Not every device can play every video. So first tell the server what your player can do, with a device profile, and let it decide:

```dart
Future<String> videoUrl(JellyfinItem movie) async {
  final info = await jellyfin.mediaInfo.postedInfo(
    itemId: movie.id,
    deviceProfile: myProfile,
    maxStreamingBitrate: 8000000,
  );
  final source = info.mediaSources.firstOrNull;
  if (source == null) throw StateError('The server has nothing to play');

  if (source.supportsDirectPlay) {
    final (url, _) = jellyfin.videos.streamUrl(
      itemId: movie.id,
      mediaSourceId: source.id,
      isStatic: true,
      playSessionId: info.playSessionId,
    );
    return url;
  }
  if (source.transcodingUrl case final path?) {
    return '${jellyfin.baseUrl}$path';
  }
  throw StateError('This video cannot be played here');
}
```

There are two outcomes. If the player can handle the file, `isStatic: true` asks for it unchanged. Otherwise the server offers a `transcodingUrl`, which converts the video while it plays. Use that one as it is, with the address of the server in front.

[Playback negotiation and reporting](https://pub.dev/documentation/dart_jellyfin/latest/topics/Playback%20negotiation%20and%20reporting-topic.html) shows how to write `myProfile`, and how to report what plays.

If a film is split into several files, [additionalParts](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinVideosApi/additionalParts.html) lists the others.

### Choosing the quality yourself

You can also skip the question and ask for a conversion with your own settings:

```dart
final (url, _) = jellyfin.videos.streamUrl(
  itemId: movie.id,
  container: 'mp4',
  videoCodec: 'h264',
  audioCodec: 'aac',
  videoBitRate: 4000000,
  audioBitRate: 192000,
  maxHeight: 720,
  playSessionId: playSessionId,
);
```

Set both bitrates, as these are what limits the data here. For the same video as HLS, see [Audio streaming and HLS](https://pub.dev/documentation/dart_jellyfin/latest/topics/Audio%20streaming%20and%20HLS-topic.html).

## Subtitles

Subtitles are among the streams of a video, together with its audio tracks. This lists them for a menu:

```dart
final source = movie.mediaSources.first;
final subtitles = [
  for (final stream in source.mediaStreams)
    if (stream.isSubtitle) stream,
];

for (final stream in subtitles) {
  print(stream.title ?? stream.language ?? 'Subtitles ${stream.index}');
}
```

Use an item from `items.byId()` for this, because lists leave out the streams unless you ask for them. When the user picks one, give its URL to the player:

```dart
final url = jellyfin.subtitles.streamUrl(
  itemId: movie.id,
  mediaSourceId: source.id,
  index: stream.index!,
  format: JellyfinSubtitlesApi.formatSrt,
);
```

The server converts between text formats, so ask for the one that your player prefers. `ass` keeps the fonts and positions that anime often uses, while the simpler ones lose them.

If your app draws the subtitles itself, `subtitles.fetch()` takes the same parameters and returns the text. It is `null` if the server no longer has that stream.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/subs.svg" width="100%" alt="Five formats: srt, vtt, which is the default, ass and ssa with their styles, and sub. Four calls give them: streamUrl for the whole file, streamWithTicksUrl from a position on, playlistUrl for HLS and fetch for the text itself, null on a 404"></picture>

Some subtitles are pictures and not text, as on Blu-ray discs. If your player cannot show them, have the server draw them into the video: pass `subtitleStreamIndex`, and `subtitleMethod: 'Encode'`, to `streamUrl` or to the HLS methods. This is heavy work for the server.

### Finding missing subtitles

If the server has a plugin for it, such as OpenSubtitles, your app can search for subtitles and add them to a film:

```dart
final found = await jellyfin.subtitles.searchRemote(
  itemId: movie.id,
  language: 'eng',
);

if (found.isNotEmpty) {
  await jellyfin.subtitles.downloadRemote(
    itemId: movie.id,
    subtitleId: found.first.id,
  );
}
```

`subtitles.upload()` adds a file that you already have. It takes the bytes as text, so pass `base64Encode(bytes)`. Both need a user with permission to manage subtitles, and only an administrator can delete them again.

Some `ass` subtitles need fonts that the device does not have. `videos.attachmentUrl()` gets those stored in the video file, and `subtitles.fallbackFonts()` lists the ones that the server offers.

## Thumbnails on the seek bar

The server can prepare small pictures of the video, to show while the user drags along the seek bar. Jellyfin calls this trickplay. To save requests, many thumbnails are packed into one image called a tile. You load the tile and show a part of it:

```dart
final source = movie.mediaSources.first;
final info = movie.trickplay[source.id]?.values.firstOrNull;
if (info == null) return; // the server has not made any

final tile = jellyfin.trickplay.tileUrl(
  itemId: movie.id,
  mediaSourceId: source.id,
  width: info.width,
  index: info.tileIndexAt(position),
);

final (:column, :row) = info.tileOffsetAt(position);
showThumbnail(
  tile,
  left: column * info.width,
  top: row * info.height,
  width: info.width,
  height: info.height,
);
```

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/trickplay.svg" width="100%" alt="A tile of 10 by 10 thumbnails, one every 10 s, with the time of each row. Position 5:43 is 343,000 ms; divided by 10,000 it gives thumbnail 34, which is in tile 0, at column 4 and row 3, the black cell of the grid"></picture>

`movie` must come from `items.byId()`, or from a list with `JellyfinItemField.trickplay` among its `fields`. There can be several widths to choose from, and the example takes the first.

## Skipping intros and credits

Plugins such as Intro Skipper mark where the intro and the credits of an episode are. Read the marks when the episode starts:

```dart
final segments = await jellyfin.mediaSegments.forItem(
  itemId: episode.id,
  includeSegmentTypes: const [
    JellyfinMediaSegmentType.intro,
    JellyfinMediaSegmentType.outro,
  ],
);
```

Then, as the position changes, look for the one that is playing, and show the button if there is one:

```dart
JellyfinMediaSegment? segmentAt(Duration position) {
  for (final segment in segments.items) {
    final (start, end) = (segment.start, segment.end);
    if (start == null || end == null) continue;
    if (position >= start && position < end) return segment;
  }
  return null;
}
```

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/segments.svg" width="100%" alt="An example episode on an axis of 45 minutes with four segments: Recap from 0:00 to 1:30, Intro from 5:00 to 6:30, Outro from 41:00 to 44:00, Preview from 44:00 to 45:00. A player shows its skip button from start to end and seeks to end on a tap"></picture>

Without such a plugin the list is empty, and no button appears.
