// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// Jellyfin sends the streams of an item twice: on the item and inside its
/// media source. Equal ones are one object, in two lists.
library;

import 'dart:convert';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:test/test.dart';

Map<String, Object?> _audio() => {
  'Codec': 'flac',
  'DisplayTitle': 'FLAC - Stereo',
  'Type': 'Audio',
  'Index': 0,
};

Map<String, Object?> _cover() => {
  'Codec': 'mjpeg',
  'Type': 'EmbeddedImage',
  'Index': 1,
};

// Through text, as an answer comes: no JSON object is shared by itself.
JellyfinItem _read(List<Object?> onSource, List<Object?> onItem) =>
    JellyfinItem.fromJson(
      jsonDecode(
            jsonEncode({
              'Id': 't',
              'Name': 'T',
              'MediaSources': [
                {'Id': 't', 'MediaStreams': onSource},
              ],
              'MediaStreams': onItem,
            }),
          )
          as Map<String, Object?>,
    );

void main() {
  test('equal streams are one object', () {
    final item = _read([_audio(), _cover()], [_audio(), _cover()]);
    final source = item.mediaSources.single.mediaStreams;
    expect(item.mediaStreams, hasLength(2));
    expect(item.mediaStreams[0], same(source[0]));
    expect(item.mediaStreams[1], same(source[1]));
    expect(item.mediaStreams[0].displayTitle, 'FLAC - Stereo');
  });

  test('the lists stay separate', () {
    final item = _read([_audio(), _cover()], [_audio(), _cover()]);
    item.mediaStreams.removeLast();
    expect(item.mediaSources.single.mediaStreams, hasLength(2));
  });

  test('a stream that differs is read on its own', () {
    for (final other in [
      {..._audio(), 'DisplayTitle': 'Other'},
      {..._audio(), 'Title': 'More'},
      {..._audio()}..remove('DisplayTitle'),
      {..._audio(), 'Extra': null}..remove('Index'),
    ]) {
      final item = _read([_audio()], [other]);
      final stream = item.mediaStreams.single;
      expect(stream, isNot(same(item.mediaSources.single.mediaStreams.single)));
      expect(stream.displayTitle, other['DisplayTitle']);
      expect(stream.title, other['Title']);
      expect(stream.index, other['Index']);
    }
  });

  test('entries that are not objects keep the rest in step', () {
    final item = _read([null, _audio(), _cover()], [_audio(), 'x', _cover()]);
    expect(item.mediaStreams.map((s) => s.codec), ['flac', 'mjpeg']);
    expect(item.mediaSources.single.mediaStreams.map((s) => s.codec), [
      'flac',
      'mjpeg',
    ]);
  });

  test('either list may be longer, or missing', () {
    expect(_read([_audio()], [_audio(), _cover()]).mediaStreams, hasLength(2));
    expect(_read([_audio(), _cover()], [_audio()]).mediaStreams, hasLength(1));
    expect(_read([], [_audio()]).mediaStreams.single.isAudio, isTrue);
    expect(_read([_audio()], []).mediaStreams, isEmpty);
  });

  test('with keepRaw each stream keeps its own JSON', () {
    JellyfinClient.keepRaw = true;
    addTearDown(() => JellyfinClient.keepRaw = false);
    final item = _read([_audio()], [_audio()]);
    final onItem = item.mediaStreams.single;
    final onSource = item.mediaSources.single.mediaStreams.single;
    expect(onItem.raw, _audio());
    expect(onSource.raw, _audio());
    expect(onItem.raw, isNot(same(onSource.raw)));
  });
}
