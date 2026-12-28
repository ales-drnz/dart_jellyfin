This page shows how to turn a track into a URL that an audio player can open. For most apps the first section is enough. The others are for downloads, and for apps that want to control how the server converts the music.

The methods here build a URL and do not contact the server. The URL already contains the token, so the player needs no headers. It also means that anyone who has the URL can use the account, so keep it out of your logs.

## Playing a track

```dart
final playSessionId = const Uuid().v4(); // from package:uuid

final url = jellyfin.audio.universalStreamUrl(
  itemId: track.id,
  containers: const ['mp3', 'aac', 'm4a', 'flac', 'ogg', 'opus', 'wav'],
  audioCodec: 'aac',
  playSessionId: playSessionId,
);
await player.open(url);
```

In `containers`, list the kinds of file that your player can open. If the track is one of them, the server sends the file as it is. If not, it converts the track while it plays, which is called transcoding, to the codec in `audioCodec`.

An `.m4a` file can hold AAC or ALAC, and many players read only the first. For those, write `'m4a|aac'` instead of `'m4a'`, and the server converts the ALAC ones. The list you get when you leave `containers` out does the same, and has the other kinds shown above.

`playSessionId` is an id that you make up for this playback. Use the same one in your reports, and the server will know which conversion to stop when the user stops. [Playback negotiation and reporting](https://pub.dev/documentation/dart_jellyfin/latest/topics/Playback%20negotiation%20and%20reporting-topic.html) explains how to send them.

### Using less data

On a mobile network, set a limit in bits per second. A track above it is converted to fit:

```dart
final url = jellyfin.audio.universalStreamUrl(
  itemId: track.id,
  audioCodec: 'aac',
  maxStreamingBitrate: 192000,
  playSessionId: playSessionId,
);
```

A converted track arrives as HLS, a playlist of short pieces that the player fetches one after the other. The playlist covers the whole track, so to start further on, seek in your player. If your player cannot read HLS, pass `transcodingProtocol: 'http'`, and `'mp3'` as both `transcodingContainer` and `audioCodec`.

## Getting the original file

```dart
final (url, _) = jellyfin.audio.directStreamUrl(itemId: track.id);
```

This always gives the file as it is stored, whatever its format. Use it when your player can open anything, or to download the original. The second value repeats the `container` you pass, in case you want it for the name of a file.

## Downloading a smaller copy

```dart
final (url, extension) = jellyfin.audio.transcodedStreamUrl(
  itemId: track.id,
  audioCodec: 'aac',
  container: 'm4a',
  audioBitRate: 192000,
  playSessionId: const Uuid().v4(),
);

await jellyfin.downloadToFile(url, '${folder.path}/${track.id}.$extension');
```

The server converts the track into one ordinary file, which you can save and open later. The container must be able to hold the codec: `m4a` goes with `aac`, and `mp3` with `mp3`.

Give each download a `playSessionId` of its own. The server looks at it to decide whether a conversion is already running, and with the same one you could receive a copy with the old settings.

`downloadToFile` comes from `package:dart_jellyfin/io.dart`, and [Events and downloads](https://pub.dev/documentation/dart_jellyfin/latest/topics/Events%20and%20downloads-topic.html) describes it.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/streaming.svg" width="100%" alt="Three builders side by side. universalStreamUrl lets the server give the file or an HLS transcode in ts segments, directStreamUrl gives the original with Static=true, transcodedStreamUrl gives one file in the codec, container and bit rate that you ask for"></picture>

## Building HLS playlists yourself

You need this if you want HLS every time, or a say in how the pieces are made. With `audioVariantUrl` you choose the quality:

```dart
final url = jellyfin.hls.audioVariantUrl(
  itemId: track.id,
  audioCodec: 'aac',
  audioBitRate: 256000,
  segmentContainer: 'mp4',
  enableAutoStreamCopy: false,
  allowAudioStreamCopy: false,
  playSessionId: playSessionId,
);
```

The two `false` values force a conversion. Without them, the server may pass the music through unchanged when the format already fits.

`audioMasterUrl` takes the same parameters and gives a playlist that can hold several qualities, among which the player chooses. The player reads either of them by itself, so you never need the URL of a single piece.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/hls.svg" width="100%" alt="Three steps: hls.audioMasterUrl gives master.m3u8 with the variants, hls.audioVariantUrl gives main.m3u8 with the segments of one variant, then the player fetches the segments. An example of 60 s of music is cut every 6 s into 10 segments"></picture>

### Video

`hls.videoMasterUrl` and `hls.videoVariantUrl` do the same for video:

```dart
final url = jellyfin.hls.videoMasterUrl(
  itemId: movie.id,
  videoCodec: 'h264',
  audioCodec: 'aac',
  videoBitRate: 8000000,
  audioBitRate: 192000,
  maxWidth: 1920,
  maxHeight: 1080,
  playSessionId: playSessionId,
);
```

It is usually better to let the server prepare this URL from a description of your player. [Video and subtitles](https://pub.dev/documentation/dart_jellyfin/latest/topics/Video%20and%20subtitles-topic.html) shows how. For a live TV channel there is `hls.videoLiveUrl`, whose playlist keeps growing.

The [JellyfinHlsApi](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinHlsApi-class.html) reference has the remaining options, such as the length of the pieces.

### More options

The rest of what the server can do with a conversion is in `JellyfinTranscodeOptions`. `audio.transcodedStreamUrl` and the methods of `videos` and `hls` that ask for one take it:

```dart
final url = jellyfin.hls.videoMasterUrl(
  itemId: movie.id,
  videoCodec: 'h264',
  audioCodec: 'aac',
  playSessionId: playSessionId,
  options: const JellyfinTranscodeOptions(
    profile: 'high',
    maxFramerate: 30,
    maxVideoBitDepth: 8,
    audioChannels: 2,
  ),
);
```

The [JellyfinTranscodeOptions](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinTranscodeOptions-class.html) reference says what each option does.

## Stopping a conversion

A conversion keeps the server busy until it knows that nobody needs it. When playback ends, or the user skips the track, tell it:

```dart
await jellyfin.playback.stopped(
  itemId: track.id,
  position: player.position,
  playSessionId: playSessionId,
);
```
