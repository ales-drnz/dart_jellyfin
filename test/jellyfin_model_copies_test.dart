// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// The copies written by hand name every field: one added to a model and
/// forgotten there would be lost without an error.
@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';

void main() {
  final source = File(
    'lib/src/models/jellyfin_item_models.dart',
  ).readAsStringSync();

  for (final (type, method) in [
    ('JellyfinItem', 'withUserData'),
    ('JellyfinUserData', 'copyWith'),
  ]) {
    test('$type.$method copies every field', () {
      final start = source.indexOf('final class $type {');
      final model = source.substring(start, source.indexOf('\n}\n', start));
      final fields = [
        for (final m in RegExp(
          r'^  final .*?(\w+);$',
          multiLine: true,
        ).allMatches(model))
          m[1]!,
      ];
      final at = model.indexOf(') => $type(', model.indexOf('$type $method('));
      final copy = model.substring(at, model.indexOf('\n  );', at));
      expect(fields, contains('raw'));
      expect(fields.length, greaterThan(8));
      expect([
        for (final field in fields)
          if (!RegExp('^    $field:', multiLine: true).hasMatch(copy)) field,
      ], isEmpty);
    });
  }
}
