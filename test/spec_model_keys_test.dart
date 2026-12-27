// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// Every JSON key a model reads is a property of one schema of the pinned
/// spec: a misspelt key, or one read from the wrong object, reads as
/// `null` for ever without an error. [_notInSpec] names the exceptions.
@TestOn('vm')
library;

import 'dart:collection';
import 'dart:convert';
import 'dart:io';
// As in spec_contract_test.dart: the VM only, and only here.
// ignore: deprecated_member_use
import 'dart:mirrors';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:test/test.dart';

/// Keys no schema of the model has, with where they come from.
const _notInSpec = <String, Map<String, String>>{
  'JellyfinItemCounts': {'AudioBookCount': 'sent by Jellyfin 13.0'},
  // `PluginManifest` has no schema in the document: the fields are those
  // 12.4 sends, in camelCase.
  'JellyfinPluginManifest': {
    'version': 'no schema',
    'changelog': 'no schema',
    'targetAbi': 'no schema',
    'status': 'no schema',
    'autoUpdate': 'no schema',
  },
};

/// Models read with more than the object.
const _skipped = {'JellyfinQueryResult'};

/// A JSON object that answers `null` to everything and notes what was asked.
final class _Asked extends MapBase<String, Object?> {
  final Set<String> read = {};

  @override
  Object? operator [](Object? key) {
    read.add('$key');
    return null;
  }

  @override
  bool containsKey(Object? key) {
    read.add('$key');
    return false;
  }

  @override
  Iterable<String> get keys => const [];

  @override
  void operator []=(String key, Object? value) => throw UnsupportedError('');

  @override
  void clear() => throw UnsupportedError('');

  @override
  Object? remove(Object? key) => throw UnsupportedError('');
}

void main() {
  final spec =
      jsonDecode(File('docs/jellyfin-openapi-stable.json').readAsStringSync())
          as Map<String, Object?>;
  final schemas =
      (spec['components']! as Map<String, Object?>)['schemas']!
          as Map<String, Object?>;
  final properties = {
    for (final MapEntry(:key, :value) in schemas.entries)
      key: {
        ...?((value! as Map<String, Object?>)['properties']
                as Map<String, Object?>?)
            ?.keys,
      },
  };

  test('every key a model reads is in the pinned spec', () {
    final library = currentMirrorSystem()
        .libraries[Uri.parse('package:dart_jellyfin/dart_jellyfin.dart')]!;
    final models = <ClassMirror>{};
    void collect(LibraryMirror from) {
      for (final d in from.declarations.values) {
        if (d is ClassMirror && !d.isPrivate) models.add(d);
      }
      for (final dep in from.libraryDependencies) {
        if (dep.isExport) collect(dep.targetLibrary!);
      }
    }

    collect(library);
    expect(reflectClass(JellyfinItem), isIn(models));

    final wrong = <String>[];
    var read = 0;
    for (final model in models) {
      final name = MirrorSystem.getName(model.simpleName);
      if (!model.declarations.containsKey(Symbol('$name.fromJson'))) continue;
      if (_skipped.contains(name)) continue;
      final asked = _Asked();
      try {
        model.newInstance(#fromJson, [asked]);
      } on Object catch (e) {
        wrong.add('$name cannot be read from an empty object: $e');
        continue;
      }
      read += asked.read.length;
      final keys = asked.read.difference({...?_notInSpec[name]?.keys});
      final best = properties.entries.reduce(
        (a, b) =>
            keys.intersection(b.value).length >
                keys.intersection(a.value).length
            ? b
            : a,
      );
      final missing = keys.difference(best.value);
      if (missing.isNotEmpty) wrong.add('$name reads $missing: ${best.key}');
    }
    printOnFailure('$read keys');
    expect(read, greaterThan(500));
    expect(wrong, isEmpty);
  });

  test('a device profile is sent under the names of the spec', () {
    const row = <String, Object?>{'Type': 'Audio'};
    final json = const JellyfinDeviceProfile(
      name: 'n',
      maxStreamingBitrate: 1,
      maxStaticBitrate: 2,
      musicStreamingTranscodingBitrate: 3,
      directPlayProfiles: [
        JellyfinDirectPlayProfile.video(
          container: 'mkv',
          audioCodec: 'flac',
          videoCodec: 'hevc',
        ),
      ],
      transcodingProfiles: [row],
      codecProfiles: [row],
      containerProfiles: [row],
      subtitleProfiles: [row],
    ).toJson();
    expect(json, hasLength(9));
    expect(json.keys.toSet().difference(properties['DeviceProfile']!), isEmpty);
    final play = (json['DirectPlayProfiles']! as List).single as Map;
    expect(play, {
      'Type': 'Video',
      'Container': 'mkv',
      'AudioCodec': 'flac',
      'VideoCodec': 'hevc',
    });
    expect(
      play.keys.toSet().difference(properties['DirectPlayProfile']!),
      isEmpty,
    );
  });
}
