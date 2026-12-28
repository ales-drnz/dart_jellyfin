// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport 'jellyfin_client.dart';
library;

import 'jellyfin_error_type.dart';

/// Exception thrown by [JellyfinClient] for any failed operation.
///
/// {@category Errors and paging}
/// {@category In a browser}
final class JellyfinException implements Exception {
  final String _message;
  final String? _path;

  /// Human-readable description of the failure. A secret in a URL it
  /// quotes (`ApiKey`, `api_key`, `secret`, a user name and password before the
  /// host) reads `REDACTED`.
  String get message => _redact(_message);

  /// Semantic category of the failure.
  final JellyfinErrorType type;

  /// HTTP status code, when the failure came from an HTTP response.
  final int? statusCode;

  /// Request path/URL that triggered the failure, when known, with the
  /// value of `ApiKey` and `api_key`, where the signed stream and download
  /// URLs carry the session token, of the `secret` of Quick Connect, and a user name and password before the
  /// host replaced by `REDACTED`.
  String? get path => _path == null ? null : _redact(_path);

  /// Underlying error (for example the transport's `ClientException`).
  /// Kept as it came: its text can quote the request URL with a token in
  /// it, so log [toString], not this.
  final Object? cause;

  /// How long the server asked the client to wait (`Retry-After`, on a
  /// `429` or `503`), when it said.
  final Duration? retryAfter;

  /// The body of the error answer as text, whole, when the server sent
  /// one ([message] holds at most its first 512 bytes). Kept so a refusal
  /// the package does not recognise can still be read, logged or shown.
  /// Kept as it came, not redacted.
  final String? body;

  /// The originating stack trace, when captured. Preserves the async stack
  /// across catch-and-rethrow so crash reporters can pinpoint the failure.
  final StackTrace? stackTrace;

  /// Creates an exception with the given message and optional metadata.
  const JellyfinException(
    String message, {
    this.type = JellyfinErrorType.unknown,
    this.statusCode,
    String? path,
    this.cause,
    this.stackTrace,
    this.retryAfter,
    this.body,
  }) : _message = message,
       _path = path;

  /// [text] with the value of every `ApiKey`, `api_key`, `secret` and `pw`
  /// query parameter, and any user name and password before a host, replaced by
  /// `REDACTED`.
  static String _redact(String text) => text
      .replaceAllMapped(_secret, (m) => '${m[1]}REDACTED')
      .replaceAll(_userInfo, '://REDACTED@');

  /// The user name and password of a URL (`https://user:password@host`).
  /// A password with a `/`, `?` or `#` in it does not end where a URL's
  /// would; a port (`host:8096/`) is no password.
  /// The lengths have a limit, so a long text costs no more than its length.
  static final RegExp _userInfo = RegExp(
    r'://(?:[^/?#\s]*|[^/?#\s@:\[]{0,256}:(?!\d+[/?#])[^\s@]{0,256})@',
  );

  static final RegExp _secret = RegExp(
    r'([?&;](?:apikey|api_key|secret|pw)=)[^&#\s]*',
    caseSensitive: false,
  );

  /// No answer from the server at all: the connection failed or timed out.
  /// The server may be down or unreachable — not the same as an answer that
  /// says no.
  bool get isNetworkFailure =>
      type == JellyfinErrorType.connection || type == JellyfinErrorType.timeout;

  /// The device refused the server's certificate: self-signed, expired or
  /// for another host name. The [type] is still
  /// [JellyfinErrorType.connection] and [isTransient] is still `true`, since
  /// the sign-in page of a public Wi-Fi causes the same error and goes
  /// away; but the retry policy does not send the request again.
  ///
  /// Read from the error of the default `dart:io` client. Always `false`
  /// in a browser, which does not say why a connection failed, and it can
  /// be `false` with a client of your own.
  bool get isCertificateError =>
      isNetworkFailure && '$cause'.contains('CERTIFICATE_VERIFY_FAILED');

  /// A failure that may pass if the same request is sent again later: a
  /// network failure, a 5xx (the server failed or is overloaded), or
  /// `429 Too Many Requests`. Not an auth error, another 4xx, a parse or
  /// state error, or a cancellation.
  bool get isTransient =>
      isNetworkFailure ||
      type == JellyfinErrorType.serverError ||
      statusCode == 429;

  /// The server answered `404`: what was asked for does not exist. For a
  /// read this is a confirmed absence, not a failure to answer.
  bool get isNotFound => type == JellyfinErrorType.notFound;

  /// The caller cancelled the request. Not a failure: ignore it rather
  /// than reporting it.
  bool get isCancelled => type == JellyfinErrorType.cancelled;

  /// The server refused the request, with `401` or `403`. To know whether the
  /// user has to sign in again, ask [isSessionRefused].
  bool get isAuthError => type.isAuthError;

  /// The server answered `401`: it does not accept the token, and the user
  /// has to sign in again. At sign-in, the name or the password is wrong.
  /// Quick Connect also answers it when it is turned off on the server.
  bool get isSessionRefused => isAuthError && statusCode == 401;

  /// The server answered `403`: it does not allow this to the user, or not
  /// at this hour. A new sign-in would not help. At sign-in, the account may
  /// be disabled.
  bool get isForbidden => isAuthError && statusCode == 403;

  @override
  String toString() {
    final parts = <String>['JellyfinException($type)'];
    if (statusCode != null) parts.add('status=$statusCode');
    if (path != null) parts.add('path=$path');
    parts.add(message);
    return parts.join(' ');
  }
}
