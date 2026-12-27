// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import 'jellyfin_query_helpers.dart';
import 'jellyfin_url_helpers.dart';

/// `GET {basePath}/{name}` for the signed-in user: the `byName` of genres,
/// studios, artists and people. `null` when [name] is empty, on a `404`,
/// and for an item that does not exist (see [existing]).
///
/// A [name] that a path cannot hold is searched for in the list at
/// [basePath], narrowed by [filter], and read by its id: `.`, `..`, and a
/// name with a slash. 12.4 does not decode the `%2F` in `{name}`: it answers
/// `404` for a person, and makes a genre with `%2F` in its name.
Future<JellyfinItem?> lookupItemByName(
  String basePath,
  String name,
  JellyfinConnection http, {
  Map<String, Object?> filter = const {},
}) async {
  if (name.isEmpty) return null;
  if (fitsInPath(name)) {
    return existing(await lookupItem('$basePath/${seg(name)}', http));
  }
  final check = http.sameSession();
  final page = await http.itemPage(basePath, {
    'searchTerm': basePath == '/Persons' ? personSearchTerm(name) : name,
    'enableImages': false,
    ...filter,
  });
  final found = page.named(name);
  if (found == null) return null;
  check();
  return lookupItem('/Items/${seg(found.id)}', http);
}

/// Whether the server reads [name] back from one segment of a path.
bool fitsInPath(String name) =>
    !name.contains('/') && name != '.' && name != '..';

/// What to search `/Persons` for to find [name]: its longest run of ASCII
/// characters.
///
/// 12.4 takes the accents and the capitals off the term, but off the names
/// only the ASCII capitals: `Crème` and `Кино` find nobody, `Cr` finds
/// `Café/Crème`. A genre or a studio is found by its whole name. A name with
/// a slash always has a run, the slash at least.
String personSearchTerm(String name) {
  var longest = '';
  for (final run in _ascii.allMatches(name)) {
    final text = run[0]!.trim();
    if (text.length > longest.length) longest = text;
  }
  return longest;
}

final RegExp _ascii = RegExp(r'[\x20-\x7e]+');

/// The item at [path] for the signed-in user, or `null` on a `404`.
Future<JellyfinItem?> lookupItem(String path, JellyfinConnection http) =>
    http.requestJsonOrNull(
      path,
      queryParameters: {'userId': ?http.userId},
      objectOf(JellyfinItem.fromJson),
    );

/// A search by name.
extension JellyfinNamed on JellyfinQueryResult<JellyfinItem> {
  /// The item named [name], ignoring case: a search also answers the names
  /// that only contain it.
  JellyfinItem? named(String name) {
    final wanted = name.toLowerCase();
    return items.where((i) => i.name.toLowerCase() == wanted).firstOrNull;
  }
}

/// [item], or `null` when its id is missing or all zeros: how Jellyfin
/// answers `200` for a genre it does not know.
JellyfinItem? existing(JellyfinItem? item) =>
    item == null || !_nonZero.hasMatch(item.id) ? null : item;

final RegExp _nonZero = RegExp('[^0-]');
