// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import '../jellyfin_vocabulary.dart';
import 'jellyfin_query_helpers.dart';

/// `/System/ActivityLog` — recent server activity.
///
/// Wraps the `ActivityLog` OpenAPI tag (1 operation). Admin only.
///
/// {@category System}
class JellyfinActivityLogApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinActivityLogApi(this._http);

  /// `GET /System/ActivityLog/Entries` — recent activity entries, the
  /// newest first.
  ///
  /// [minDate] and [maxDate] bound the time. [name], [overview],
  /// [shortOverview] and [username] keep the entries that contain that text,
  /// [type] the entries of one kind (`AuthenticationSucceeded`, …),
  /// [severity] those of one level and [itemId] those about one item.
  /// [hasUserId] tells the users' own doings from the server's. [sortBy] with
  /// [descending] changes the order.
  Future<JellyfinQueryResult<JellyfinActivityLogEntry>> entries({
    int? startIndex,
    int? limit,
    DateTime? minDate,
    DateTime? maxDate,
    bool? hasUserId,
    String? name,
    String? overview,
    String? shortOverview,
    String? type,
    String? itemId,
    String? username,
    JellyfinLogLevel? severity,
    List<JellyfinActivitySortField> sortBy = const [],
    bool descending = false,
  }) => _http.requestJson(
    '/System/ActivityLog/Entries',
    queryParameters: {
      'startIndex': ?startIndex,
      'limit': ?limit,
      'minDate': ?minDate?.toUtc().toIso8601String(),
      'maxDate': ?maxDate?.toUtc().toIso8601String(),
      'hasUserId': ?hasUserId,
      'name': ?name,
      'overview': ?overview,
      'shortOverview': ?shortOverview,
      'type': ?type,
      'itemId': ?itemId,
      'username': ?username,
      'severity': ?severity,
      ...sorting(sortBy, descending),
    },
    queryResultOf(JellyfinActivityLogEntry.fromJson),
  );
}
