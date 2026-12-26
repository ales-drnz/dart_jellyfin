// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';

/// `/Library/VirtualFolders` — server-side library configuration.
///
/// Wraps the `LibraryStructure` OpenAPI tag (8 operations). Admin
/// only. Used by the dashboard "Libraries" page to add, rename, and
/// remove libraries, and to manage the physical folder roots backing
/// each library.
///
/// {@category System}
class JellyfinLibraryStructureApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinLibraryStructureApi(this._http);

  /// `GET /Library/VirtualFolders` — list every configured library.
  Future<List<JellyfinVirtualFolder>> list() => _http.requestJson(
    '/Library/VirtualFolders',
    listOf(JellyfinVirtualFolder.fromJson),
  );

  /// `POST /Library/VirtualFolders` — create a new library.
  Future<void> add({
    String? name,
    String? collectionType,
    List<String> paths = const [],
    Map<String, Object?>? libraryOptions,
    bool refreshLibrary = false,
  }) async {
    final qp = <String, Object?>{
      'refreshLibrary': refreshLibrary,
      'name': ?name,
      'collectionType': ?collectionType,
      if (paths.isNotEmpty) 'paths': paths,
    };
    await _http.request<void>(
      '/Library/VirtualFolders',
      method: 'POST',
      queryParameters: qp,
      data: libraryOptions == null ? null : {'LibraryOptions': libraryOptions},
    );
  }

  /// `DELETE /Library/VirtualFolders?name={name}` — delete a library. The
  /// media files stay on disk.
  ///
  /// Pass [refreshLibrary] `true` to see it go: without it, 12.4 still
  /// listed the library in `library.userViews` afterwards, once even after
  /// a full scan.
  Future<void> remove({
    required String name,
    bool refreshLibrary = false,
  }) async {
    await _http.request<void>(
      '/Library/VirtualFolders',
      method: 'DELETE',
      queryParameters: {'name': name, 'refreshLibrary': refreshLibrary},
    );
  }

  /// `POST /Library/VirtualFolders/Name?name={old}&newName={new}` —
  /// rename a library.
  Future<void> rename({
    required String name,
    required String newName,
    bool refreshLibrary = false,
  }) async {
    await _http.request<void>(
      '/Library/VirtualFolders/Name',
      method: 'POST',
      queryParameters: {
        'name': name,
        'newName': newName,
        'refreshLibrary': refreshLibrary,
      },
    );
  }

  /// `POST /Library/VirtualFolders/LibraryOptions` — update the
  /// options of a library (metadata fetchers, image fetchers,
  /// chapter image config, …).
  Future<void> updateLibraryOptions(Map<String, Object?> body) async {
    await _http.request<void>(
      '/Library/VirtualFolders/LibraryOptions',
      method: 'POST',
      data: body,
    );
  }

  /// `POST /Library/VirtualFolders/Paths?refreshLibrary=...` —
  /// add a physical folder to a library.
  Future<void> addMediaPath({
    required Map<String, Object?> body,
    bool refreshLibrary = false,
  }) async {
    await _http.request<void>(
      '/Library/VirtualFolders/Paths',
      method: 'POST',
      queryParameters: {'refreshLibrary': refreshLibrary},
      data: body,
    );
  }

  /// `DELETE /Library/VirtualFolders/Paths?name=...&path=...` —
  /// remove a physical folder from a library.
  Future<void> removeMediaPath({
    required String name,
    required String path,
    bool refreshLibrary = false,
  }) async {
    await _http.request<void>(
      '/Library/VirtualFolders/Paths',
      method: 'DELETE',
      queryParameters: {
        'name': name,
        'path': path,
        'refreshLibrary': refreshLibrary,
      },
    );
  }

  /// `POST /Library/VirtualFolders/Paths/Update` — update a
  /// physical folder's options (e.g. network credentials).
  Future<void> updateMediaPath(Map<String, Object?> body) async {
    await _http.request<void>(
      '/Library/VirtualFolders/Paths/Update',
      method: 'POST',
      data: body,
    );
  }
}
