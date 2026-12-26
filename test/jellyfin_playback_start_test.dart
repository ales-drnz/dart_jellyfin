// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// What `playback.start` puts in its body.
library;

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:test/test.dart';

import '_helpers/capturing_client.dart';

void main() {
  late CapturingAdapter adapter;
  late JellyfinClient jf;

  setUp(() {
    adapter = CapturingAdapter();
    jf = capturingClient(adapter);
  });

  test('without the state of the player, none is sent', () async {
    await jf.playback.start(itemId: 't');
    expect(adapter.last!.json, {
      'ItemId': 't',
      'PlayMethod': 'DirectPlay',
      'CanSeek': true,
    });
  });

  test('the state of the player goes with the names of progress', () async {
    await jf.playback.start(
      itemId: 't',
      position: const Duration(seconds: 90),
      isPaused: false,
      isMuted: true,
      volumeLevel: 40,
      order: JellyfinPlaybackOrder.shuffle,
      repeat: JellyfinRepeatMode.all,
    );
    final start = adapter.last!.json! as Map;
    await jf.playback.progress(
      itemId: 't',
      position: const Duration(seconds: 90),
      isPaused: false,
      isMuted: true,
      volumeLevel: 40,
      order: JellyfinPlaybackOrder.shuffle,
      repeat: JellyfinRepeatMode.all,
    );
    expect(start['PositionTicks'], 900000000);
    expect(start, {...adapter.last!.json! as Map, 'CanSeek': true});
  });
}
