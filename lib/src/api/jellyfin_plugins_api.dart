// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import 'jellyfin_url_helpers.dart';

/// `/Plugins` — installed plugin management.
///
/// Wraps the `Plugins` OpenAPI tag (9 operations). Admin only.
/// Plugins are addons that extend Jellyfin: metadata providers,
/// channel sources, image fetchers, etc.
///
/// {@category System}
class JellyfinPluginsApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinPluginsApi(this._http);

  /// `GET /Plugins` — every installed plugin.
  Future<List<JellyfinPluginInfo>> list() =>
      _http.requestJson('/Plugins', listOf(JellyfinPluginInfo.fromJson));

  /// `DELETE /Plugins/{pluginId}` — uninstall every version of a
  /// plugin.
  Future<void> uninstall({required String pluginId}) async {
    await _http.request<void>('/Plugins/${seg(pluginId)}', method: 'DELETE');
  }

  /// `DELETE /Plugins/{pluginId}/{version}` — uninstall a specific
  /// version.
  Future<void> uninstallVersion({
    required String pluginId,
    required String version,
  }) async {
    await _http.request<void>(
      '/Plugins/${seg(pluginId)}/${seg(version)}',
      method: 'DELETE',
    );
  }

  /// `POST /Plugins/{pluginId}/{version}/Enable`.
  Future<void> enable({
    required String pluginId,
    required String version,
  }) async {
    await _http.request<void>(
      '/Plugins/${seg(pluginId)}/${seg(version)}/Enable',
      method: 'POST',
    );
  }

  /// `POST /Plugins/{pluginId}/{version}/Disable`.
  Future<void> disable({
    required String pluginId,
    required String version,
  }) async {
    await _http.request<void>(
      '/Plugins/${seg(pluginId)}/${seg(version)}/Disable',
      method: 'POST',
    );
  }

  /// `GET /Plugins/{pluginId}/{version}/Image` — URL to the plugin
  /// thumbnail (signed with the session token).
  String imageUrl({required String pluginId, required String version}) {
    return '${_http.requireBaseUrl()}/Plugins/$pluginId/${Uri.encodeComponent(version)}'
        '/Image${_http.apiKeyQuery}';
  }

  /// `GET /Plugins/{pluginId}/Configuration` — fetch a plugin's
  /// current configuration document.
  ///
  /// Stays a map: each plugin defines its own settings, and the API
  /// document types it only as the empty `BasePluginConfiguration`.
  Future<Map<String, Object?>> configuration({required String pluginId}) async {
    final res = await _http.request<Map<String, Object?>>(
      '/Plugins/${seg(pluginId)}/Configuration',
    );
    return res.data ?? const {};
  }

  /// `POST /Plugins/{pluginId}/Configuration` — replace the plugin's
  /// configuration.
  Future<void> updateConfiguration({
    required String pluginId,
    required Map<String, Object?> configuration,
  }) async {
    await _http.request<void>(
      '/Plugins/${seg(pluginId)}/Configuration',
      method: 'POST',
      data: configuration,
    );
  }

  /// `POST /Plugins/{pluginId}/Manifest` — get the plugin's manifest.
  Future<JellyfinPluginManifest> manifest({required String pluginId}) async =>
      _http.requestJson(
        '/Plugins/${seg(pluginId)}/Manifest',
        method: 'POST',
        objectOrEmptyOf(JellyfinPluginManifest.fromJson),
      );
}
