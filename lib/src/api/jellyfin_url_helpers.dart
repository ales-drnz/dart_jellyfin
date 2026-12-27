// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// What the URL builders share: the URLs a player or an image widget
/// opens itself, signed with `ApiKey` because it sends no auth header.
/// Not exported.
///
/// @docImport '../jellyfin_client.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_error_type.dart';
import '../jellyfin_exception.dart';

/// URLs a player, an image widget or a download opens on its own.
extension JellyfinUrls on JellyfinConnection {
  /// The full URL of [path] on the server. Each value of [query] is
  /// form-encoded; an entry whose value is `null` is left out.
  ///
  /// Throws a [JellyfinErrorType.state] [JellyfinException] before
  /// [JellyfinClient.connect].
  String url(String path, [Map<String, Object?> query = const {}]) {
    final base = baseUrl;
    if (base == null) {
      throw const JellyfinException(
        'No base URL — call JellyfinClient.connect() first.',
        type: JellyfinErrorType.state,
      );
    }
    final out = StringBuffer(base)..write(path);
    var separator = '?';
    query.forEach((key, value) {
      if (value == null) return;
      out.write('$separator$key=${Uri.encodeQueryComponent('$value')}');
      separator = '&';
    });
    return out.toString();
  }

  /// [url] signed with the token, as `ApiKey`.
  ///
  /// Throws a [JellyfinErrorType.state] [JellyfinException] before
  /// [JellyfinClient.connect] or [JellyfinClient.setSession].
  String signedUrl(String path, [Map<String, Object?> query = const {}]) {
    final token = this.token;
    if (token == null && baseUrl != null) {
      throw const JellyfinException(
        'No token — call JellyfinClient.setSession() first.',
        type: JellyfinErrorType.state,
      );
    }
    return url(path, {'ApiKey': ?token, ...query});
  }
}

/// [value] as one segment of a request path, percent-encoded: an id, a
/// name, a language, a command. A space or a `/` in it cannot change the
/// route.
///
/// Throws an [ArgumentError] for an empty value, `.` or `..`: those are
/// not ids, and a path would be resolved around them. For the methods
/// that send a request: a URL builder does not check its ids, since an app
/// calls it while it draws.
String seg(String value) {
  if (value.isEmpty || value == '.' || value == '..') {
    throw ArgumentError.value(value, 'id', 'not usable in a request path');
  }
  return Uri.encodeComponent(value);
}
