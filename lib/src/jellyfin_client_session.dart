// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// The way from a client to its connection's session, for code of this
/// package outside the client class. Not exported.
library;

import 'jellyfin_client.dart';
import 'jellyfin_connection.dart';
import 'jellyfin_error_type.dart';
import 'jellyfin_exception.dart';

final Expando<JellyfinConnection> _connections = Expando();

/// Notes that [client] sends through [connection].
void registerConnection(JellyfinClient client, JellyfinConnection connection) =>
    _connections[client] = connection;

/// Something that differs once the user of [client] has changed: the
/// token and the user id. `null` for an app's stand-in for the client,
/// which has no connection.
Object? sessionOf(JellyfinClient client) => switch (_connections[client]) {
  null => null,
  final connection => _userOf(connection),
};

Object _userOf(JellyfinConnection connection) =>
    (connection.token, connection.userId);

/// For a call that takes several requests: a check to run before each of
/// them. It throws a [JellyfinErrorType.state] error once [connection] has
/// another user or another server than when [sameSession] was called.
///
/// [groups] says that some of the ids may have been sent by then, and
/// words the error so.
void Function() sameSession(
  JellyfinConnection connection, {
  bool groups = true,
}) {
  final user = _userOf(connection);
  final server = connection.baseUrl;
  return () {
    if (_userOf(connection) == user && connection.baseUrl == server) return;
    throw JellyfinException(
      groups
          ? 'The user or the server changed before all the ids were sent. '
                'The groups of 100 already sent stay done.'
          : 'The user or the server changed before the request was sent.',
      type: JellyfinErrorType.state,
    );
  };
}
