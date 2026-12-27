// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

import 'package:meta/meta.dart';

import 'jellyfin_auth_header.dart';
import 'jellyfin_error_type.dart';
import 'jellyfin_exception.dart';
import 'shared/transport.dart';

/// The connection to one Jellyfin server, shared by every sub-API: the
/// transport, with Jellyfin's headers and user. Not exported.
///
/// Jellyfin binds an array parameter with either a comma- or a
/// pipe-delimited model binder depending on the endpoint, and both take
/// repeated values verbatim without splitting. So the repeated key that
/// [request] sends for a `List` is the one encoding that is correct
/// everywhere, and it also survives values that contain the delimiter.
final class JellyfinConnection extends JellyfinTransport {
  final _User _user;
  final _Life _life;

  /// Responses at least this large are decoded — and, for the typed calls,
  /// parsed into models — on a background isolate instead of the caller's.
  ///
  /// Below the threshold the isolate hop costs more than the decode it
  /// saves. In a Flutter app the caller's isolate is the UI thread, so
  /// above it this is the difference between a smooth list and a dropped
  /// frame. Override per client with the `jsonIsolateThreshold` argument.
  ///
  /// Parsing elsewhere is not free for the caller either. The worker
  /// shares the caller's heap, and each of its garbage collections, which
  /// copy the decoded tree while it grows, pauses the caller too: about
  /// 15-30 ms in all for a 16 MB page, against 250 ms to parse it inline.
  /// A page of 100 items, some 170 KB, pauses it for less than a
  /// millisecond. It cuts jank, it does not remove it — fetch pages, not
  /// whole libraries.
  static const int defaultJsonIsolateThreshold = 50 * 1024;

  /// Creates a connection; see [JellyfinTransport.new].
  JellyfinConnection({
    required super.credentials,
    super.baseUrl,
    super.httpClient,
    super.connectTimeout,
    super.maxConnectionsPerHost,
    super.coalesceGets,
    super.receiveTimeout,
    super.jsonIsolateThreshold = defaultJsonIsolateThreshold,
    super.retryPolicy,
  }) : _user = _User(),
       _life = _Life();

  /// A view of [parent] whose requests are cancelled by [cancelToken]; see
  /// [JellyfinTransport.scoped].
  JellyfinConnection.scoped(JellyfinConnection super.parent, super.cancelToken)
    : _user = parent._user,
      _life = parent._life,
      super.scoped();

  /// Authenticated user id, or `null` if no session is active.
  String? get userId => _user.id;

  /// Sets the authenticated user id.
  set userId(String? value) {
    if (value == _user.id) return;
    _user.id = value;
    userChanged();
  }

  /// `true` when [baseUrl], [token], and [userId] are all set.
  bool get isAuthenticated =>
      baseUrl != null && token != null && userId != null;

  @override
  void close() {
    _life.closed = true;
    super.close();
  }

  /// Throws a [JellyfinErrorType.state] [JellyfinException] after [close],
  /// for what opens a connection without a request of the transport.
  void requireOpen() {
    if (_life.closed) {
      throw const JellyfinException(
        'JellyfinClient.close() has been called.',
        type: JellyfinErrorType.state,
      );
    }
  }

  /// Only the `Authorization: MediaBrowser` header carries the session. It
  /// embeds `Token="…"`, the sole auth path Jellyfin 12 honours by default
  /// (`EnableLegacyAuthorization` is off, and the `X-Emby-Authorization` /
  /// `X-MediaBrowser-Token` headers are rejected).
  @override
  @protected
  Map<String, String> headersWith(String? token) => {
    'Accept': 'application/json',
    'Authorization': JellyfinAuthHeader.build(credentials, token: token),
  };

  @override
  @protected
  Set<String> get credentialHeaders => const {
    'authorization',
    'x-emby-authorization',
    'x-emby-token',
    'x-mediabrowser-token',
    'proxy-authorization',
    'cookie',
  };
}

/// The signed-in user, one for a connection and its scoped views.
final class _User {
  String? id;
}

/// Whether the client is closed, one for a connection and its scoped views.
final class _Life {
  bool closed = false;
}
