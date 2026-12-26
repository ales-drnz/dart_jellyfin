// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import '../jellyfin_vocabulary.dart';
import 'jellyfin_url_helpers.dart';

/// `/MediaSegments/*` — skip-intro/recap/outro markers.
///
/// Wraps the `MediaSegments` OpenAPI tag (1 operation). Segments are
/// produced by Jellyfin plugins (e.g. Intro Skipper) and consumed by
/// players to expose a "skip" button at the right moment.
///
/// {@category Video and subtitles}
class JellyfinMediaSegmentsApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinMediaSegmentsApi(this._http);

  /// `/MediaSegments/{itemId}` — every segment registered on this item.
  ///
  /// Filter to specific kinds with [includeSegmentTypes], using the
  /// canonical strings from [JellyfinMediaSegmentType]
  /// (e.g. `['Intro', 'Outro']`).
  Future<JellyfinQueryResult<JellyfinMediaSegment>> forItem({
    required String itemId,
    List<String> includeSegmentTypes = const [],
  }) async {
    final qp = <String, Object?>{};
    if (includeSegmentTypes.isNotEmpty) {
      qp['includeSegmentTypes'] = includeSegmentTypes;
    }
    return _http.requestJson(
      '/MediaSegments/${seg(itemId)}',
      queryParameters: qp,
      queryResultOf(JellyfinMediaSegment.fromJson),
    );
  }
}
