// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// A refused token and a refused permission, told apart.
library;

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:test/test.dart';

void main() {
  JellyfinException answer(int status) => JellyfinException(
    'HTTP $status',
    type: JellyfinErrorType.fromHttpStatus(status),
    statusCode: status,
  );

  test('a 403 is not a refused session', () {
    final e = answer(403);
    expect(e.isAuthError, isTrue);
    expect(e.isForbidden, isTrue);
    expect(e.isSessionRefused, isFalse);
  });

  test('a 401 is a refused session', () {
    final e = answer(401);
    expect(e.isAuthError, isTrue);
    expect(e.isSessionRefused, isTrue);
    expect(e.isForbidden, isFalse);
  });

  test('any other error is neither', () {
    for (final e in [
      answer(404),
      answer(500),
      const JellyfinException('off', type: JellyfinErrorType.connection),
    ]) {
      expect(e.isSessionRefused, isFalse, reason: '$e');
      expect(e.isForbidden, isFalse, reason: '$e');
    }
  });
}
