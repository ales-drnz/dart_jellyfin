// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
/// @docImport '../jellyfin_error_type.dart';
library;

import '../jellyfin_client_session.dart';
import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import 'jellyfin_query_helpers.dart';
import 'jellyfin_url_helpers.dart';

/// `/Collections` — manage Jellyfin's "Collection" item type.
///
/// Wraps the `Collection` OpenAPI tag (3 operations). Collections are
/// hand-curated groupings (e.g. "Star Wars saga", "Best of 2024").
/// They live as `BoxSet`-typed items and can be browsed through
/// `items.list()` like any other item.
///
/// {@category Library}
class JellyfinCollectionApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinCollectionApi(this._http);

  /// `POST /Collections` — create a new collection.
  ///
  /// Answers the new collection's id in
  /// [JellyfinCollectionCreationResult.id]. An answer without an id
  /// throws a `parse` error.
  ///
  /// [ids] travel in the URL: for more than about 200, create the
  /// collection first and give them to [addItems].
  Future<JellyfinCollectionCreationResult> create({
    String? name,
    List<String> ids = const [],
    String? parentId,
    bool? isLocked,
  }) {
    final qp = <String, Object?>{
      'name': ?name,
      if (ids.isNotEmpty) 'ids': ids,
      'parentId': ?parentId,
      'isLocked': ?isLocked,
    };

    return _http.requestJson(
      '/Collections',
      method: 'POST',
      queryParameters: qp,
      requiredObjectOf(JellyfinCollectionCreationResult.fromJson, keys: ['Id']),
    );
  }

  /// `POST /Collections/{collectionId}/Items?ids={ids}` — splice
  /// items into the collection.
  ///
  /// Sent in groups of 100, because the ids travel in the URL. When a group
  /// fails, the server's error is thrown and the groups before it are
  /// already in the collection. A change of user or server between two
  /// groups stops the call with a [JellyfinErrorType.state] error.
  Future<void> addItems({
    required String collectionId,
    required List<String> ids,
  }) async {
    final check = sameSession(_http);
    for (final group in idGroups(ids)) {
      check();
      await _http.request<void>(
        '/Collections/${seg(collectionId)}/Items',
        method: 'POST',
        queryParameters: {'ids': group},
      );
    }
  }

  /// `DELETE /Collections/{collectionId}/Items?ids={ids}` — remove
  /// items from the collection (they keep existing as library items).
  ///
  /// Sent in groups of 100, like [addItems]: when one fails, the groups
  /// before it are already removed.
  Future<void> removeItems({
    required String collectionId,
    required List<String> ids,
  }) async {
    final check = sameSession(_http);
    for (final group in idGroups(ids)) {
      check();
      await _http.request<void>(
        '/Collections/${seg(collectionId)}/Items',
        method: 'DELETE',
        queryParameters: {'ids': group},
      );
    }
  }
}
