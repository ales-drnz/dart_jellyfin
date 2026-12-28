// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
/// @docImport 'jellyfin_user_api.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';

/// Quick Connect flow.
///
/// 1. Caller (the device that wants in) calls [initiate] → shows the
///    6-character [JellyfinQuickConnectState.code] to the user.
/// 2. User authorises on another already-logged-in device.
/// 3. Caller polls [state] until [JellyfinQuickConnectState.authenticated]
///    is true.
/// 4. Caller calls
///    [JellyfinUserApi.authenticateWithQuickConnect] with the now-final
///    secret to get the real access token.
///
/// {@category Client and sign-in}
class JellyfinQuickConnectApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinQuickConnectApi(this._http);

  /// Whether the server allows Quick Connect.
  Future<bool> enabled() async {
    final res = await _http.request<Object?>('/QuickConnect/Enabled');
    return res.data == true;
  }

  /// Start a new Quick Connect attempt — returns the `Secret` to keep
  /// (poll with it) and the `Code` to display to the user. An answer
  /// without either is a `parse` error.
  Future<JellyfinQuickConnectState> initiate() => _http.requestJson(
    '/QuickConnect/Initiate',
    requiredObjectOf(
      JellyfinQuickConnectState.fromJson,
      keys: const ['Secret', 'Code'],
    ),
    method: 'POST',
  );

  /// Poll Quick Connect state.
  ///
  /// Once `authenticated` flips to true, call
  /// [JellyfinUserApi.authenticateWithQuickConnect] with the same secret.
  Future<JellyfinQuickConnectState> state({required String secret}) =>
      _http.requestJson(
        '/QuickConnect/Connect',
        requiredObjectOf(JellyfinQuickConnectState.fromJson),
        queryParameters: {'secret': secret},
      );

  /// Approve a code from an already-authenticated device — i.e. the
  /// "authorise other device" flow. [userId] signs that device in as another
  /// user, which only an administrator may do.
  Future<bool> authorize({required String code, String? userId}) async {
    final res = await _http.request<Object?>(
      '/QuickConnect/Authorize',
      method: 'POST',
      queryParameters: {'code': code, 'userId': ?userId},
    );
    return res.data == true;
  }
}
