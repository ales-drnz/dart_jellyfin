// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// `delete`, `rename` and `update` of a playlist can wait before they are
/// sent. A change of user or of server meanwhile must stop them.
library;

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:test/test.dart';

import '_helpers/capturing_client.dart';
import '_helpers/timers.dart';

const _credentials = JellyfinCredentials(
  client: 'c',
  device: 'd',
  deviceId: 'device-1',
  version: '1',
);

/// Runs [body] without sitting through the settling wait.
Future<void> _settled(Future<void> Function() body) => notingTimers(
  body,
  skip: (wait) => wait <= JellyfinPlaylistsApi.renameSettle,
);

void main() {
  late CapturingAdapter adapter;
  late JellyfinClient client;

  setUp(() {
    adapter = CapturingAdapter();
    client = JellyfinClient(
      credentials: _credentials,
      baseUrl: 'http://one.test',
      httpClient: adapter,
    )..setSession(token: 'alice', userId: 'a');
  });

  tearDown(() => client.close());

  final calls = <String, Future<void> Function()>{
    'delete': () => client.playlists.delete(playlistId: 'p'),
    'rename': () => client.playlists.rename(playlistId: 'p', name: 'n'),
    'update': () => client.playlists.update(playlistId: 'p', name: 'n'),
  };
  final changes = <String, void Function()>{
    'another user': () => client.setSession(token: 'bob', userId: 'b'),
    'another server': () => client.connect('http://two.test'),
  };

  for (final MapEntry(key: name, value: call) in calls.entries) {
    for (final MapEntry(key: what, value: change) in changes.entries) {
      test('$name with nothing to wait for is not sent after $what', () async {
        final pending = call();
        change();
        // Nothing, or as the first user to the first server.
        await pending.then<void>((_) {}, onError: (Object _) {});
        for (final r in adapter.requests) {
          expect(r.uri.host, 'one.test');
          expect('${r.headers}', contains('alice'));
        }
      });

      test(
        '$name that waited is not sent after $what',
        () => _settled(() async {
          await client.playlists.addItems(playlistId: 'p', itemIds: ['i']);
          final pending = call();
          change();
          await expectLater(
            pending,
            throwsA(
              isA<JellyfinException>().having(
                (e) => e.type,
                'type',
                JellyfinErrorType.state,
              ),
            ),
          );
          expect(adapter.requests, hasLength(1));
        }),
      );
    }

    test(
      '$name is sent after the wait when nothing changed',
      () => _settled(() async {
        await client.playlists.addItems(playlistId: 'p', itemIds: ['i']);
        await call();
        expect(adapter.requests, hasLength(2));
      }),
    );
  }
}
