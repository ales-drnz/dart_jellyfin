// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// What the sub-APIs share when they ask and read. Not exported.
library;

import 'dart:math' show min;

import '../jellyfin_connection.dart';
import '../jellyfin_exception.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import '../jellyfin_vocabulary.dart';
import '../shared/text_body.dart';

/// The answer of [call], or `null` when the server answers `404`: for a
/// read of one thing by its id or name, a confirmed absence is an answer,
/// not a failure. Every other error is thrown as it came.
Future<T?> nullOnNotFound<T>(Future<T?> Function() call) async {
  try {
    return await call();
  } on JellyfinException catch (e) {
    if (e.isNotFound) return null;
    rethrow;
  }
}

/// How many ids a call puts in one URL. Jellyfin answers `414` to an
/// address over 8 KB, which 194 to 219 ids reach on 12.4 depending on the
/// route, and a proxy in front of it may allow less.
const int idsPerRequest = 100;

/// [ids] in groups of [idsPerRequest], in order; none for an empty list.
Iterable<List<T>> idGroups<T>(List<T> ids) sync* {
  for (var i = 0; i < ids.length; i += idsPerRequest) {
    yield ids.sublist(i, min(i + idsPerRequest, ids.length));
  }
}

/// Requests that several sub-APIs send.
extension JellyfinLookups on JellyfinConnection {
  /// The items a list route answers to the signed-in user.
  ///
  /// An entry of [query] that asks for nothing is not sent: `null`, an
  /// empty list, an empty `searchTerm`. A `userId` in it wins over the
  /// signed-in one.
  Future<JellyfinQueryResult<JellyfinItem>> itemPage(
    String path,
    Map<String, Object?> query,
  ) => requestJson(
    path,
    queryResultOf(JellyfinItem.fromJson),
    queryParameters: {
      'userId': ?userId,
      for (final MapEntry(:key, :value) in query.entries)
        if (value != null &&
            !(value is List && value.isEmpty) &&
            !(key == 'searchTerm' && value == ''))
          key: value,
    },
  );

  /// [JellyfinConnection.requestJson], answering `null` on a `404` (see
  /// [nullOnNotFound]) and for an empty body, as [parse] decides.
  Future<R?> requestJsonOrNull<R>(
    String path,
    R? Function(Object? json) parse, {
    Map<String, Object?>? queryParameters,
  }) => nullOnNotFound(
    () => requestJson(path, parse, queryParameters: queryParameters),
  );

  /// The body of a `GET` to [path] as text — a subtitle or lyric file —
  /// decoded by its byte-order mark, then the response's `charset`, then
  /// as UTF-8 with a Latin-1 fallback (see [decodeTextBody]). `null` on a
  /// `404` and for an empty body.
  Future<String?> requestTextOrNull(String path) => nullOnNotFound(() async {
    final res = await requestBytes(path, absoluteUrl: false);
    final body = res.data;
    if (body == null || body.isEmpty) return null;
    return decodeTextBody(body, contentType: res.contentType);
  });
}

/// `sortBy` with its `sortOrder`, or nothing without a column: the server
/// ignores an order that has none.
Map<String, Object?> sorting(List<JellyfinSortField> sortBy, bool descending) =>
    {
      if (sortBy.isNotEmpty) ...{
        'sortBy': sortBy,
        'sortOrder': descending ? 'Descending' : 'Ascending',
      },
    };
