This page is about the two conversations that a player has with the server. Before playing, it can ask in which form this device should receive a video. While playing, it reports what the user hears or watches. Every app needs the second part. For music, you can skip the first.

## Reporting what plays

The server knows what your app plays only if you tell it. With the reports it fills the "Continue watching" row, counts plays, and shows your app in the dashboard. They also keep a conversion running for as long as you need it.

Send one when playback starts, one about every 10 seconds, one at each pause and resume, and one at the end:

```dart
class PlaybackReporter {
  PlaybackReporter(this.jellyfin, this.player, this.track, this.playSessionId);

  final JellyfinClient jellyfin;
  final MyPlayer player;
  final JellyfinItem track;
  final String playSessionId;
  Timer? _timer;
  bool _stopped = false;

  /// One queue for every track, so that a track's `start` never overtakes
  /// the `stopped` of the one before.
  static Future<void> _last = Future.value();

  Future<void> start() {
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => progress());
    final position = player.position;
    return _send(() => jellyfin.playback.start(
          itemId: track.id,
          position: position,
          playSessionId: playSessionId,
        ));
  }

  /// Call this on pause, resume and seek too.
  Future<void> progress() async {
    if (_stopped) return;
    final position = player.position;
    final isPaused = !player.isPlaying;
    await _send(() => jellyfin.playback.progress(
          itemId: track.id,
          position: position,
          isPaused: isPaused,
          playSessionId: playSessionId,
        ));
  }

  /// Pass the length of the track when it played to its end.
  Future<void> stop(Duration position) {
    _timer?.cancel();
    _stopped = true;
    return _send(() => jellyfin.playback.stopped(
          itemId: track.id,
          position: position,
          playSessionId: playSessionId,
        ));
  }

  /// Sends one report at a time, in order.
  static Future<void> _send(Future<void> Function() report) =>
      _last = _last.then((_) async {
        try {
          await report();
        } on JellyfinException {
          // A lost report should not disturb playback.
        }
      });
}
```

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/reports.svg" width="100%" alt="Position against time over 60 s, with a pause from 24 to 36 s. Reports are points on the line: start() at 0, progress every 10 s in blue, progress at once at pause and resume in black, stopped() at 60 s. Your app sends every one of them"></picture>

`MyPlayer` stands for your own player. `playSessionId` must be the one in the URL that you are playing, because this is how `stopped` finds the conversion to end. If you asked the server how to play the item, use `info.playSessionId`. Otherwise make one up, as in [Audio streaming and HLS](https://pub.dev/documentation/dart_jellyfin/latest/topics/Audio%20streaming%20and%20HLS-topic.html).

The reports must arrive in order. A `progress` that reaches the server after `stopped` makes it believe that the track plays again. For this reason each report waits for the one before, and nothing follows `stop`.

Give `start` the position when the user resumes from the middle, or other devices show 0:00 until the first `progress`.

The dashboard shows whether an item is being converted. The reports say `directPlay` unless you pass `method: JellyfinPlayMethod.transcode` to `start` and `progress`. Both can also carry the volume and the shuffle and repeat modes, which matter if other devices control your app.

For a video, they can also say which audio and subtitles are on, with `audioStreamIndex` and `subtitleStreamIndex`. Send them with every `progress` too, not only with `start`. If playback ends because of an error, pass `failed: true` to `stopped`.

### When a play counts

For a song, Jellyfin 12.4 adds one to the play count at `start`, however little the user hears. So send `start` once for each track, and not again after a pause. When a track ends and the next begins, send `stopped` for the first and `start` for the second.

Jellyfin 13 is planned to count at `stopped` instead, by how much was played. Pass the real position there, and the whole length for a track played to its end, and your app is ready for both.

For what the user played while offline, see [User data and images](https://pub.dev/documentation/dart_jellyfin/latest/topics/User%20data%20and%20images-topic.html).

### Keeping a conversion alive

A player that sends `progress` every 10 seconds needs nothing else. If there is a stretch in which you have nothing to report, for example a long wait before the first `start`, tell the server that you still want the conversion:

```dart
await jellyfin.playback.ping(playSessionId: playSessionId);
```

## Asking how to play a video

A device profile describes what your player can do. This one plays common files, and accepts H.264 in HLS for the rest:

```dart
const myProfile = JellyfinDeviceProfile(
  name: 'MyApp',
  maxStreamingBitrate: 20000000,
  directPlayProfiles: [
    JellyfinDirectPlayProfile.video(
      container: 'mp4,mkv',
      videoCodec: 'h264,hevc',
      audioCodec: 'aac,ac3,mp3',
    ),
  ],
  transcodingProfiles: [
    {
      'Type': 'Video',
      'Protocol': 'hls',
      'Container': 'ts',
      'VideoCodec': 'h264',
      'AudioCodec': 'aac',
    },
  ],
);
```

`directPlayProfiles` lists what the player opens without help. `transcodingProfiles` says what the server should produce when a file is not among them. Describe your player honestly: if you promise too much, the user gets a black screen, and if you promise too little, the server converts for nothing.

Send the profile with the item that the user wants to play:

```dart
final info = await jellyfin.mediaInfo.postedInfo(
  itemId: movie.id,
  deviceProfile: myProfile,
  maxStreamingBitrate: 8000000,
);
final source = info.mediaSources.firstOrNull;
```

A source is one version of the film. Each says whether it can play directly, and has a `transcodingUrl` when it has to be converted. [Video and subtitles](https://pub.dev/documentation/dart_jellyfin/latest/topics/Video%20and%20subtitles-topic.html) has the code that turns the answer into a URL.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/info.svg" width="100%" alt="mediaInfo.postedInfo sends the device profile. If the first source has supportsDirectPlay, videos.streamUrl plays the file; otherwise baseUrl plus transcodingUrl. A live source with requiresOpening goes through openLiveStream before it is streamed"></picture>

You can also choose a language here, with `audioStreamIndex` and `subtitleStreamIndex`. The [JellyfinDeviceProfile](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinDeviceProfile-class.html) reference describes the finer rules, such as limits for one codec.

`mediaInfo.info()` asks without a profile, and the server then assumes an average player. It is good enough to read the details of a track.

## Opening a live channel

A TV channel has to be opened before it plays, so that the server can reserve a tuner. Ask how to play it as you do for a film, and let the server open it in the same request:

```dart
final info = await jellyfin.mediaInfo.postedInfo(
  itemId: channel.id,
  deviceProfile: myProfile,
  autoOpenLiveStream: true,
);
final live = info.mediaSources.firstOrNull;
if (live == null) {
  showError('This channel is not available');
  return;
}
liveStreamId = live.liveStreamId;
await play(live);
```

Play the source that comes back in the same way as that of a film. When the user leaves the channel, close it, or the tuner stays busy:

```dart
if (liveStreamId case final id?) {
  await jellyfin.mediaInfo.closeLiveStream(liveStreamId: id);
}
```

## Measuring the connection

To choose a sensible `maxStreamingBitrate`, download some test data and see how long it takes:

```dart
final watch = Stopwatch()..start();
final bytes = await jellyfin.mediaInfo.bitrateTestBytesLength(size: 1000000);
watch.stop();

final bitsPerSecond = (bytes ?? 0) * 8 * 1000000 ~/ watch.elapsedMicroseconds;
final maxBitrate = bitsPerSecond * 7 ~/ 10;
```

Leave some room, as the last line does, because the speed changes during a film.
