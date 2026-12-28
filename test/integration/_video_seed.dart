// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// The films, the shows and the TV source the integration suite filters.
///
/// Every filter of `parameters_integration_test.dart` needs an item that
/// matches and one that does not, so the two films differ in all they can:
///
/// * `Test Movie (2020)`, from the music seed's days: 320x240, no sound, no
///   metadata;
/// * `Rich Movie (2010)`: 1280x720, two audio tracks, subtitles, a trailer,
///   a theme song and an `.nfo` with ratings, ids, a plot and people. It
///   runs for 400 seconds: Jellyfin keeps no position under 300.
///
/// `Running Show` has three episodes and goes on; `Ended Show` has one and is
/// over. The TV source has two channels whose guide is generated around the
/// current time.
library;

import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';

import '_library_options.dart';

/// Generates what is missing in [dir] and makes the server read it.
Future<void> ensureVideoSeed(JellyfinClient client, String dir) async {
  await _films(dir);
  await _shows(dir);
  await _tv(dir);

  final libraries = {
    for (final folder in await client.libraryStructure.list()) folder.name,
  };
  var added = false;
  for (final (name, type) in const [
    ('Movies', 'movies'),
    ('Shows', 'tvshows'),
  ]) {
    if (libraries.contains(name)) continue;
    print('   ▶ Adding the $name library');
    await client.libraryStructure.add(
      name: name,
      collectionType: type,
      paths: ['/media/$name'],
      libraryOptions: offlineLibraryOptions,
    );
    added = true;
  }
  if (added) await _scan(client);
  await _guide(client);
}

Future<void> _films(String dir) async {
  final film = '$dir/Movies/Rich Movie (2010)';
  if (File('$film/theme.mp3').existsSync()) return;
  print('   ▶ ffmpeg: generating a film with everything');
  await Directory(film).create(recursive: true);
  await _write('$film/Rich Movie (2010).nfo', '''
<?xml version="1.0" encoding="utf-8"?>
<movie>
  <title>Rich Movie</title>
  <year>2010</year>
  <premiered>2010-06-01</premiered>
  <plot>A film with a plot.</plot>
  <rating>8.1</rating>
  <mpaa>PG-13</mpaa>
  <uniqueid type="imdb" default="true">tt0000001</uniqueid>
  <uniqueid type="tmdb">1</uniqueid>
  <actor><name>Test Actor</name><role>Hero</role><type>Actor</type></actor>
  <director>Test Director</director>
  <lockdata>false</lockdata>
</movie>
''');
  await _write('$dir/subtitles.srt', '''
1
00:00:01,000 --> 00:00:09,000
Hello
''');
  await _ffmpeg([
    ...['-f', 'lavfi', '-i', 'color=c=orange:s=1280x720:d=400:r=24'],
    ...['-f', 'lavfi', '-i', 'sine=440:d=400'],
    ...['-f', 'lavfi', '-i', 'sine=880:d=400'],
    ...['-i', '$dir/subtitles.srt'],
    ...['-map', '0', '-map', '1', '-map', '2', '-map', '3'],
    ...['-c:v', 'libx264', '-preset', 'ultrafast', '-g', '24'],
    ...['-pix_fmt', 'yuv420p', '-c:a', 'aac', '-c:s', 'srt'],
    ...['-metadata:s:a:0', 'language=eng', '-metadata:s:a:1', 'language=ita'],
    ...['-metadata:s:s:0', 'language=eng'],
    '$film/Rich Movie (2010).mkv',
  ]);
  await _ffmpeg([
    ...['-f', 'lavfi', '-i', 'color=c=red:s=320x180:d=2:r=24'],
    ...['-c:v', 'libx264', '-pix_fmt', 'yuv420p'],
    '$film/Rich Movie (2010)-trailer.mp4',
  ]);
  // Last: it says that the rest is there.
  await _ffmpeg([
    ...['-f', 'lavfi', '-i', 'sine=300:d=2', '$film/theme.mp3'],
  ]);
}

Future<void> _shows(String dir) async {
  Future<void> show(String name, int year, String status, int episodes) async {
    final folder = '$dir/Shows/$name ($year)';
    final last = '$folder/Season 01/$name S01E0$episodes.mp4';
    if (File(last).existsSync()) return;
    print('   ▶ ffmpeg: generating $name');
    await Directory('$folder/Season 01').create(recursive: true);
    await _write('$folder/tvshow.nfo', '''
<?xml version="1.0" encoding="utf-8"?>
<tvshow><title>$name</title><year>$year</year><status>$status</status></tvshow>
''');
    for (var i = 1; i <= episodes; i++) {
      await _ffmpeg([
        ...['-f', 'lavfi', '-i', 'color=c=green:s=320x180:d=2:r=24'],
        ...['-c:v', 'libx264', '-pix_fmt', 'yuv420p'],
        '$folder/Season 01/$name S01E0$i.mp4',
      ]);
    }
  }

  await show('Running Show', 2019, 'Continuing', 3);
  await show('Ended Show', 2005, 'Ended', 1);
}

/// Two channels, with an hour of each kind of programme in turn, from
/// yesterday to the day after tomorrow.
Future<void> _tv(String dir) async {
  await Directory('$dir/TV').create(recursive: true);
  await _write('$dir/TV/channels.m3u', '''
#EXTM3U
#EXTINF:-1 tvg-id="ch1" tvg-chno="1",Channel One
http://127.0.0.1:8096/one.ts
#EXTINF:-1 tvg-id="ch2" tvg-chno="2",Channel Two
http://127.0.0.1:8096/two.ts
''');
  String two(int n) => '$n'.padLeft(2, '0');
  String stamp(DateTime t) =>
      '${t.year}${two(t.month)}${two(t.day)}${two(t.hour)}0000 +0000';
  final now = DateTime.now().toUtc();
  final start = DateTime.utc(now.year, now.month, now.day - 1);
  const kinds = ['Movie', 'Series', 'News', 'Kids', 'Sports'];
  final guide = StringBuffer('<?xml version="1.0" encoding="utf-8"?>\n<tv>\n');
  for (final channel in const [1, 2]) {
    guide.writeln(
      '<channel id="ch$channel"><display-name>$channel</display-name></channel>',
    );
  }
  for (final channel in const [1, 2]) {
    for (var hour = 0; hour < 96; hour++) {
      final kind = kinds[(hour + channel) % kinds.length];
      final at = start.add(Duration(hours: hour));
      guide.writeln(
        '<programme channel="ch$channel" start="${stamp(at)}" '
        'stop="${stamp(at.add(const Duration(hours: 1)))}">'
        '<title>${kind == 'Series' ? 'Daily Show' : '$kind $channel-$hour'}'
        '</title><category>$kind</category>'
        '${kind == 'Series' ? '<episode-num system="xmltv_ns">0.$hour.0/1</episode-num>' : ''}'
        '</programme>',
      );
    }
  }
  guide.writeln('</tv>');
  await _write('$dir/TV/guide.xml', '$guide');
}

Future<void> _guide(JellyfinClient client) async {
  final config = (await client.request<Map<String, Object?>>(
    '/System/Configuration/livetv',
  )).data!;
  if ((config['TunerHosts'] as List?)?.isEmpty ?? true) {
    print('   ▶ Adding the TV source');
    await client.liveTv.addTunerHost(const {
      'Type': 'm3u',
      'Url': '/media/TV/channels.m3u',
      'FriendlyName': 'Test TV',
      'TunerCount': 2,
    });
  }
  // The server keeps its copy of a guide for an hour, by provider: only a
  // new provider makes it read the file just written.
  for (final old in (config['ListingProviders'] as List? ?? const [])) {
    await client.liveTv.deleteListingProvider(id: (old as Map)['Id'] as String);
  }
  await client.liveTv.addListingProvider(
    body: const {
      'Type': 'xmltv',
      'Path': '/media/TV/guide.xml',
      'EnableAllTuners': true,
      'MovieCategories': ['Movie'],
      'KidsCategories': ['Kids'],
      'NewsCategories': ['News'],
      'SportsCategories': ['Sports'],
    },
  );
  final task = (await client.scheduledTasks.list()).firstWhere(
    (t) => t.key == 'RefreshGuide',
  );
  await client.scheduledTasks.start(taskId: task.id);
  await _until(
    'the TV guide',
    () async =>
        (await client.liveTv.programs(isAiring: true)).items.length >= 2,
  );
}

Future<void> _scan(JellyfinClient client) async {
  await client.library.refresh();
  var asked = 0;
  await _until('the films and the shows', () async {
    final counts = await client.library.counts();
    // As in the bootstrap: a scan can start before the library is there.
    if (++asked % 8 == 0) await client.library.refresh();
    return counts.movieCount >= 2 && counts.episodeCount >= 4;
  });
}

Future<void> _until(String what, Future<bool> Function() ready) async {
  for (var i = 0; i < 30; i++) {
    await Future<void>.delayed(const Duration(seconds: 2));
    if (await ready()) {
      print('   ✓ The server has $what');
      return;
    }
  }
  stderr.writeln('\n✗ The server did not read $what in a minute.');
  exit(1);
}

Future<void> _write(String path, String text) =>
    File(path).writeAsString(text.trimLeft());

Future<void> _ffmpeg(List<String> arguments) async {
  final r = await Process.run('ffmpeg', [
    '-y',
    '-loglevel',
    'error',
    ...arguments,
  ]);
  if (r.exitCode != 0) {
    stderr.writeln('ffmpeg failed: ${r.stderr}');
    exit(1);
  }
}
