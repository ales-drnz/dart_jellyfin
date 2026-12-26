// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
/// @docImport 'jellyfin_plugins_api.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import 'jellyfin_url_helpers.dart';

/// `/Packages` and `/Repositories` — install new plugins from a
/// repository.
///
/// Wraps the `Package` OpenAPI tag (6 operations). Admin only.
/// Pairs with [JellyfinPluginsApi]: this sub-API handles
/// discovery/install, that one handles the lifecycle of an installed
/// plugin.
///
/// {@category System}
class JellyfinPackagesApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinPackagesApi(this._http);

  /// `GET /Packages` — list every package the server can install.
  Future<List<JellyfinPackageInfo>> list() =>
      _http.requestJson('/Packages', listOf(JellyfinPackageInfo.fromJson));

  /// `GET /Packages/{name}` — info for one package (releases,
  /// download urls, dependencies).
  Future<JellyfinPackageInfo> byName({
    required String name,
    String? assemblyGuid,
  }) async {
    final qp = <String, Object?>{'assemblyGuid': ?assemblyGuid};
    return _http.requestJson(
      '/Packages/${seg(name)}',
      queryParameters: qp,
      objectOrEmptyOf(JellyfinPackageInfo.fromJson),
    );
  }

  /// `POST /Packages/Installed/{name}` — start installing a package.
  Future<void> install({
    required String name,
    String? assemblyGuid,
    String? version,
    String? repositoryUrl,
  }) async {
    final qp = <String, Object?>{
      'assemblyGuid': ?assemblyGuid,
      'version': ?version,
      'repositoryUrl': ?repositoryUrl,
    };
    await _http.request<void>(
      '/Packages/Installed/${seg(name)}',
      method: 'POST',
      queryParameters: qp,
    );
  }

  /// `DELETE /Packages/Installing/{packageId}` — cancel an in-flight
  /// install.
  Future<void> cancelInstall({required String packageId}) async {
    await _http.request<void>(
      '/Packages/Installing/${seg(packageId)}',
      method: 'DELETE',
    );
  }

  /// `GET /Repositories` — list configured plugin repositories.
  Future<List<JellyfinRepository>> repositories() =>
      _http.requestJson('/Repositories', listOf(JellyfinRepository.fromJson));

  /// `POST /Repositories` — replace the list of configured plugin
  /// repositories. Pass the full new list as [body].
  Future<void> setRepositories(List<Map<String, Object?>> body) async {
    await _http.request<void>('/Repositories', method: 'POST', data: body);
  }
}
