// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import 'jellyfin_url_helpers.dart';

/// `/DisplayPreferences/*` — per-client UI state, stored on the
/// server so layout choices follow the user across devices.
///
/// Wraps the `DisplayPreferences` OpenAPI tag (2 operations). The
/// `displayPreferencesId` is the namespace inside which the
/// preferences live (e.g. `usersettings`, or a library id for
/// library-scoped layout state). The `client` query parameter
/// disambiguates between different clients writing into the same id.
///
/// {@category User data and images}
class JellyfinDisplayPreferencesApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinDisplayPreferencesApi(this._http);

  /// `GET /DisplayPreferences/{id}` — fetch one preference document.
  Future<JellyfinDisplayPreferences> get({
    required String displayPreferencesId,
    required String client,
  }) async {
    final qp = <String, Object?>{'client': client, 'userId': ?_http.userId};
    return _http.requestJson(
      '/DisplayPreferences/${seg(displayPreferencesId)}',
      objectOrEmptyOf(JellyfinDisplayPreferences.fromJson),
      queryParameters: qp,
    );
  }

  /// `POST /DisplayPreferences/{id}` — replace the document.
  Future<void> update({
    required String displayPreferencesId,
    required String client,
    required JellyfinDisplayPreferences preferences,
  }) async {
    final qp = <String, Object?>{'client': client, 'userId': ?_http.userId};
    await _http.request<void>(
      '/DisplayPreferences/${seg(displayPreferencesId)}',
      method: 'POST',
      queryParameters: qp,
      data: preferences.toJson(),
    );
  }
}
