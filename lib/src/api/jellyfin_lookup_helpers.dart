// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import 'jellyfin_query_helpers.dart';
import 'jellyfin_url_helpers.dart';

/// Internal helper shared by the `byName` lookups on Genres, MusicGenres,
/// Studios, Artists, and Persons.
///
/// Issues `GET {basePath}/{name}` (with the current `userId` attached when
/// available), decodes the body into a [JellyfinItem], and returns null when
/// [name] is empty, the server responds 404 (no item matches) or with an item that
/// does not exist (see [existing]).
///
/// Not exported from the package barrel; intended for use only by the API
/// wrappers in this directory.
Future<JellyfinItem?> lookupItemByName(
  String basePath,
  String name,
  JellyfinConnection http,
) async {
  if (name.isEmpty) return null;
  final qp = <String, Object?>{};
  final userId = http.userId;
  if (userId != null) qp['userId'] = userId;
  return nullOnNotFound(() async {
    final res = await http.request<Map<String, Object?>>(
      '$basePath/${seg(name)}',
      queryParameters: qp,
    );
    final data = res.data;
    if (data == null) return null;
    return existing(JellyfinItem.fromJson(data));
  });
}

/// [item], or `null` when its id is missing or all zeros: how Jellyfin
/// answers `200` for a genre it does not know.
JellyfinItem? existing(JellyfinItem? item) =>
    item == null || !_nonZero.hasMatch(item.id) ? null : item;

final RegExp _nonZero = RegExp('[^0-]');
