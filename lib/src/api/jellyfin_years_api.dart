// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import '../jellyfin_vocabulary.dart';
import 'jellyfin_lookup_helpers.dart';
import 'jellyfin_query_helpers.dart';

/// `/Years*` — release-year browse buckets.
///
/// Wraps the `Years` OpenAPI tag (2 operations). The unit of return
/// is a [JellyfinItem] per year, with `name` set to the year number.
///
/// {@category Library}
class JellyfinYearsApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinYearsApi(this._http);

  /// `GET /Years` — every year that has at least one matching item.
  Future<JellyfinQueryResult<JellyfinItem>> list({
    String? parentId,
    int startIndex = 0,
    int? limit,
    List<JellyfinSortField> sortBy = const [],
    bool descending = false,
    List<JellyfinItemField> fields = const [],
    List<JellyfinItemKind> includeItemTypes = const [],
    List<JellyfinItemKind> excludeItemTypes = const [],
    List<JellyfinMediaType> mediaTypes = const [],
    bool enableUserData = true,
    int? imageTypeLimit,
    List<String> enableImageTypes = const [],
    bool recursive = true,
    bool enableImages = true,
  }) async {
    final qp = <String, Object?>{
      'startIndex': startIndex,
      'recursive': recursive,
      'enableUserData': enableUserData,
      'enableImages': enableImages,
      ...browseQuery(
        userId: _http.userId,
        parentId: parentId,
        limit: limit,
        sortBy: sortBy,
        descending: descending,
        fields: fields,
        includeItemTypes: includeItemTypes,
        excludeItemTypes: excludeItemTypes,
        imageTypeLimit: imageTypeLimit,
        enableImageTypes: enableImageTypes,
      ),
      if (mediaTypes.isNotEmpty) 'mediaTypes': mediaTypes,
    };

    return _http.requestJson(
      '/Years',
      queryParameters: qp,
      queryResultOf(JellyfinItem.fromJson),
    );
  }

  /// `GET /Years/{year}` — the entry of a single year.
  ///
  /// Not a way to ask whether the library has anything from [year]: for a
  /// year it does not know, the server creates an entry, which stays, and
  /// answers that (verified on 12.4). To check without writing, use
  /// `items.count(years: [year])`. `null` on a `404`.
  Future<JellyfinItem?> byYear({required int year}) async {
    final qp = <String, Object?>{'userId': ?_http.userId};
    return existing(
      await _http.requestJsonOrNull(
        '/Years/$year',
        objectOf(JellyfinItem.fromJson),
        queryParameters: qp,
      ),
    );
  }
}
