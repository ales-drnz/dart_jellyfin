// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

import 'dart:async';
import 'dart:io';

import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Opens the notifications WebSocket on `dart:io`.
///
/// [connectTimeout] bounds the handshake: past it the attempt is aborted
/// and `ready` fails with a [TimeoutException]. A timeout on `ready`
/// alone left the TCP connect to an address that never answers running
/// for the system's own limit, about two minutes, holding a socket and
/// keeping the isolate alive after `close()`. The same opener as
/// dart_plex's.
WebSocketChannel connectNotificationsSocket(
  Uri uri, {
  Duration? connectTimeout,
}) {
  final client = HttpClient()..connectionTimeout = connectTimeout;
  var socket = WebSocket.connect(uri.toString(), customClient: client).then((
    webSocket,
  ) {
    // The upgraded socket is detached: the client holds nothing more.
    client.close();
    return webSocket;
  });
  if (connectTimeout != null) {
    socket = socket.timeout(
      connectTimeout,
      onTimeout: () {
        client.close(force: true);
        throw TimeoutException('WebSocket handshake', connectTimeout);
      },
    );
  }
  return IOWebSocketChannel(socket);
}
