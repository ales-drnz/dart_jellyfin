// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
library;

import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../jellyfin_connection.dart';
import '../jellyfin_error_type.dart';
import '../jellyfin_events.dart';
import '../jellyfin_exception.dart';
import '../shared/ws_connect_io.dart'
    if (dart.library.js_interop) '../shared/ws_connect_web.dart';

/// Opens the notifications WebSocket at [uri] in the app's own way; see
/// the `webSocketConnector` of [JellyfinClient.new].
///
/// [uri] is a `ws` or `wss` URL and carries the token in its query: do
/// not log it. [connectTimeout] is how long the handshake may take. The
/// client stops waiting after it in any case; pass it on so that the
/// attempt itself stops too.
///
/// {@category Events and downloads}
typedef JellyfinWebSocketConnector =
    WebSocketChannel Function(Uri uri, Duration connectTimeout);

/// `/socket` — server-push notifications stream.
///
/// Wraps the upstream WebSocket endpoint (not modelled as a normal
/// OpenAPI operation). After [connect] the server starts pushing
/// events: session updates, library refreshes, scheduled-task
/// progress, user-data changes, etc.
///
/// [connect] emits untyped [JellyfinNotification] frames; the
/// [JellyfinNotificationEvents.events] stream extension (or
/// [JellyfinNotification.event]) decodes them into typed [JellyfinEvent]s:
///
/// ```dart
/// final messages = await jf.notifications.connect();
/// messages.events().listen((event) {
///   switch (event) {
///     case JellyfinUserDataChangedEvent(:final changes):
///       for (final c in changes) favorites.set(c.itemId, c.isFavorite);
///     case JellyfinLibraryChangedEvent():
///       library.reload();
///     case _:
///   }
/// });
/// ```
///
/// Remote-control frames (`Play`, `Playstate`, `GeneralCommand`) reach the
/// socket of the session that owns the access token — the device that
/// signed in — not a session another client opened with the same token.
///
/// The transport speaks the upstream protocol:
///   * client sends `{"MessageType":"KeepAlive"}` every ~30 s
///   * client subscribes to specific channels with
///     `{"MessageType":"SessionsStart","Data":"0,1500"}` (interval in
///     ms) or similar
///   * server pushes `{"MessageType":"<type>","Data":{...}}` frames
///
/// Cancel the [Stream] subscription or call [close] to disconnect.
///
/// {@category Events and downloads}
class JellyfinNotificationsApi {
  static final _handshakeStatus = RegExp(r'HTTP status code: (\d{3})\b');

  final JellyfinConnection _http;
  final JellyfinWebSocketConnector _open;

  /// The open socket, or `null`.
  _Socket? _socket;

  /// The handshake in flight; completed by [close] to abort it.
  Completer<void>? _connecting;
  int? _closeCode;
  String? _closeReason;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  ///
  /// [connector] opens the socket in place of the default.
  JellyfinNotificationsApi(this._http, {JellyfinWebSocketConnector? connector})
    : _open =
          connector ??
          ((uri, timeout) =>
              connectNotificationsSocket(uri, connectTimeout: timeout));

  /// True while a socket is open.
  bool get isConnected => _socket != null;

  /// The close code of the last socket when it ended on its own: the one
  /// the server sent, `1005` when its close frame carried none, `1006` when
  /// the connection dropped without a close frame. `null` while connected
  /// and when this side ended it, as [close] and `idleTimeout` do.
  int? get closeCode => _closeCode;

  /// The close reason that came with [closeCode], if any.
  String? get closeReason => _closeReason;

  /// Open the `/socket` WebSocket and start emitting
  /// [JellyfinNotification]s. Throws [JellyfinException] of type
  /// [JellyfinErrorType.state] when no base URL or token has been
  /// configured, a socket is already open or opening, or the client is
  /// closed,
  /// [JellyfinErrorType.connection] if the socket cannot be opened,
  /// [JellyfinErrorType.auth] if the server refused the token,
  /// [JellyfinErrorType.timeout] when the handshake takes longer than
  /// [connectTimeout], and [JellyfinErrorType.cancelled] if [close] is
  /// called meanwhile. A browser does not tell a refusal from another
  /// failure: there it is a [JellyfinErrorType.connection] error too.
  ///
  /// Awaits the socket handshake before returning, so the returned stream
  /// is live and [isConnected] is only `true` (and the keep-alive timer
  /// only armed) once the connection is actually open.
  ///
  /// [keepAliveInterval] is how often this client sends a `KeepAlive`
  /// frame; it does not change any timeout on the server. The server
  /// closes the socket after ~60 s of silence, so keep it well under
  /// that — the default 30 s is.
  ///
  /// The server answers each `KeepAlive` at once, so a socket on which
  /// nothing arrives for [idleTimeout] has lost its server, though the
  /// connection may never say so: a host that went to sleep, a network
  /// that changed, a NAT that forgot the mapping. The stream then gets a
  /// [JellyfinErrorType.timeout] error and ends, and the socket is closed.
  /// [idleTimeout] must be longer than [keepAliveInterval]; `null` turns
  /// the check off.
  ///
  /// The stream ends when the socket does, whoever closed it; why is in
  /// [closeCode]. There is no automatic reconnection. Call [connect] again
  /// from the stream's `onDone` to reopen it; the Events topic has a loop
  /// that does.
  Future<Stream<JellyfinNotification>> connect({
    Duration keepAliveInterval = const Duration(seconds: 30),
    Duration connectTimeout = const Duration(seconds: 15),
    Duration? idleTimeout = const Duration(seconds: 60),
  }) async {
    if (idleTimeout != null && idleTimeout <= keepAliveInterval) {
      throw ArgumentError.value(
        idleTimeout,
        'idleTimeout',
        'must be longer than keepAliveInterval ($keepAliveInterval)',
      );
    }
    if (_socket != null || _connecting != null) {
      throw const JellyfinException(
        'Already connected. Call close() before re-connecting.',
        type: JellyfinErrorType.state,
      );
    }
    _http.requireOpen();
    final base = _http.baseUrl;
    final token = _http.token;
    if (base == null || token == null) {
      throw const JellyfinException(
        'No base URL or token. Call connect() and setSession() first.',
        type: JellyfinErrorType.state,
      );
    }
    final wsUrl = _toWs(
      '$base/socket?ApiKey=${Uri.encodeQueryComponent(token)}'
      '&deviceId=${Uri.encodeQueryComponent(_http.credentials.deviceId)}',
    );

    final abort = _connecting = Completer<void>();
    WebSocketChannel? opening;
    try {
      opening = _open(Uri.parse(wsUrl), connectTimeout);
      await Future.any([opening.ready.timeout(connectTimeout), abort.future]);
    } catch (e, st) {
      if (identical(_connecting, abort)) _connecting = null;
      // A channel that never opened still holds a socket attempt.
      opening?.sink.close().ignore();
      throw _openError(e, st, connectTimeout);
    }
    final channel = opening;
    if (abort.isCompleted) {
      channel.sink.close().ignore();
      throw const JellyfinException(
        'WebSocket closed while connecting.',
        type: JellyfinErrorType.cancelled,
      );
    }
    _connecting = null;
    _closeCode = null;
    _closeReason = null;

    final socket = _Socket(channel);
    _socket = socket;
    socket.controller.onCancel = () {
      // The last listener left: nobody reads the socket any more.
      if (!socket.controller.hasListener) unawaited(_release(socket));
    };
    if (idleTimeout != null) {
      socket.watch(idleTimeout, () {
        if (!identical(_socket, socket)) return;
        socket.controller.addError(
          JellyfinException(
            'Nothing arrived on the WebSocket for '
            '${_words(idleTimeout)}: the server is gone',
            type: JellyfinErrorType.timeout,
          ),
        );
        unawaited(_release(socket));
      });
    }
    socket.subscription = channel.stream.listen(
      (message) {
        socket.heard();
        if (message is String) {
          final notif = _decode(message);
          if (notif != null) socket.controller.add(notif);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        socket.controller.addError(
          JellyfinException(
            'WebSocket error: $error',
            type: JellyfinErrorType.connection,
            cause: error,
            stackTrace: stackTrace,
          ),
          stackTrace,
        );
      },
      onDone: () {
        if (identical(_socket, socket)) {
          _closeCode = channel.closeCode;
          _closeReason = channel.closeReason;
        }
        unawaited(_release(socket, closeChannel: false));
      },
      cancelOnError: false,
    );
    socket.keepAlive = Timer.periodic(keepAliveInterval, (_) {
      try {
        channel.sink.add(jsonEncode({'MessageType': 'KeepAlive'}));
      } catch (_) {
        // socket already closed; the onDone handler will clean up.
      }
    });

    return socket.controller.stream;
  }

  /// Send an arbitrary frame (e.g. `SessionsStart`, `ScheduledTasksInfoStart`).
  /// See <https://api.jellyfin.org/openapi/jellyfin-openapi-stable.json>
  /// for the upstream message catalog.
  void send({required String messageType, Object? data}) {
    final socket = _socket;
    if (socket == null) {
      throw const JellyfinException(
        'Not connected. Call connect() first.',
        type: JellyfinErrorType.state,
      );
    }
    socket.channel.sink.add(
      jsonEncode({'MessageType': messageType, 'Data': ?data}),
    );
  }

  /// Subscribe to the sessions channel. Convenience for
  /// `send('SessionsStart', '0,$intervalMs')`.
  void startSessions({Duration interval = const Duration(seconds: 2)}) {
    send(messageType: 'SessionsStart', data: '0,${interval.inMilliseconds}');
  }

  /// Stop the sessions subscription.
  void stopSessions() {
    send(messageType: 'SessionsStop');
  }

  /// Subscribe to scheduled-task progress.
  void startScheduledTasks({Duration interval = const Duration(seconds: 1)}) {
    send(
      messageType: 'ScheduledTasksInfoStart',
      data: '0,${interval.inMilliseconds}',
    );
  }

  /// Stop the scheduled-task subscription.
  void stopScheduledTasks() {
    send(messageType: 'ScheduledTasksInfoStop');
  }

  /// Subscribe to new activity-log entries, which arrive as
  /// `JellyfinActivityLogEvent`. Admin only.
  void startActivityLog({Duration interval = const Duration(seconds: 1)}) {
    send(
      messageType: 'ActivityLogEntryStart',
      data: '0,${interval.inMilliseconds}',
    );
  }

  /// Stop the activity-log subscription.
  void stopActivityLog() {
    send(messageType: 'ActivityLogEntryStop');
  }

  /// Disconnect the socket and release resources, also while it is still
  /// connecting, which makes the pending [connect] throw
  /// [JellyfinErrorType.cancelled]. Does nothing when no socket is open.
  Future<void> close() async {
    final connecting = _connecting;
    _connecting = null;
    if (connecting != null && !connecting.isCompleted) connecting.complete();
    final socket = _socket;
    if (socket != null) await _release(socket);
  }

  /// Lets go of [socket] — and of nothing else: a socket opened after it
  /// is not touched, however late this one finishes closing.
  Future<void> _release(_Socket socket, {bool closeChannel = true}) async {
    if (identical(_socket, socket)) _socket = null;
    socket.dispose();
    if (closeChannel) {
      try {
        await socket.channel.sink.close();
      } catch (_) {
        // Already closed, or closing failed: there is nothing left to free.
      }
    }
  }

  /// [d] for a message: whole seconds as such, anything else in
  /// milliseconds.
  static String _words(Duration d) => d.inMilliseconds % 1000 == 0
      ? '${d.inSeconds} s'
      : '${d.inMilliseconds} ms';

  JellyfinException _openError(Object error, StackTrace st, Duration timeout) {
    final cause = error is WebSocketChannelException
        ? error.inner ?? error
        : error;
    if (cause is TimeoutException) {
      return JellyfinException(
        'WebSocket handshake timed out after ${_words(timeout)}.',
        type: JellyfinErrorType.timeout,
        cause: cause,
        stackTrace: st,
      );
    }
    // `dart:io` names the status of a refused upgrade in the message; a
    // browser tells a page nothing.
    final status = int.tryParse(
      _handshakeStatus.firstMatch('$cause')?.group(1) ?? '',
    );
    return JellyfinException(
      'WebSocket connection failed: $cause',
      type: status == 401 || status == 403
          ? JellyfinErrorType.auth
          : JellyfinErrorType.connection,
      statusCode: status,
      cause: cause,
      stackTrace: st,
    );
  }

  JellyfinNotification? _decode(String message) {
    try {
      final decoded = jsonDecode(message);
      if (decoded is Map<String, Object?>) {
        return JellyfinNotification.fromJson(decoded);
      }
    } catch (_) {
      // Swallow malformed frames; consumers can still see the raw
      // socket via the JellyfinException if they need it.
    }
    return null;
  }

  String _toWs(String httpUrl) {
    if (httpUrl.startsWith('https://')) {
      return 'wss://${httpUrl.substring(8)}';
    }
    if (httpUrl.startsWith('http://')) {
      return 'ws://${httpUrl.substring(7)}';
    }
    return httpUrl;
  }
}

/// One open socket with what serves it.
final class _Socket {
  final WebSocketChannel channel;
  final StreamController<JellyfinNotification> controller =
      StreamController<JellyfinNotification>.broadcast();
  StreamSubscription<Object?>? subscription;
  Timer? keepAlive;

  /// Fires when nothing has arrived for the idle timeout; `null` when the
  /// check is off.
  Timer? _idle;
  Duration? _idleTimeout;
  void Function()? _onIdle;

  _Socket(this.channel);

  /// Calls [onIdle] once nothing has arrived for [timeout].
  void watch(Duration timeout, void Function() onIdle) {
    _idleTimeout = timeout;
    _onIdle = onIdle;
    heard();
  }

  /// A frame arrived: the idle timeout starts again.
  void heard() {
    final timeout = _idleTimeout;
    if (timeout == null) return;
    _idle?.cancel();
    _idle = Timer(timeout, _onIdle!);
  }

  /// Stops the keep-alive, the idle check, the reading and the stream
  /// handed to the app.
  void dispose() {
    keepAlive?.cancel();
    _idle?.cancel();
    _idleTimeout = null;
    unawaited(subscription?.cancel());
    if (!controller.isClosed) unawaited(controller.close());
  }
}
