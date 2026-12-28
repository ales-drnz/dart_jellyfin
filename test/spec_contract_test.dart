// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// Contract test against the pinned OpenAPI document.
///
/// Every public method of every sub-API is called through `dart:mirrors`
/// with stand-in arguments — every optional parameter filled, so every
/// query parameter the wrapper can send is sent — and each request that
/// leaves the client is checked against `docs/jellyfin-openapi-stable.json`
/// (Jellyfin 12.4.0; source and checksum in `_helpers/spec_watchdog.dart`):
///
/// * its path matches a documented route,
/// * that route documents its HTTP method,
/// * every query parameter is one the route declares.
///
/// Jellyfin ignores a query parameter it does not know and answers 200 with
/// a *wider* result, so a misspelt or misplaced parameter is invisible
/// everywhere else. Here it fails the suite — unless it is listed in
/// [_allowedExtras] with the reason it is right anyway.
@TestOn('vm')
library;

import 'package:test/test.dart';

import '_helpers/spec_calls.dart';

/// Query parameters a route does not declare, with why they are sent.
/// Keys are `METHOD /spec/route`, values parameter name → reason.
const _allowedExtras = <String, Map<String, String>>{
  // ApiKey authenticates URLs a player opens itself (no auth header). The
  // 12.x document declares only the Authorization header (securitySchemes:
  // CustomAuthentication) and no query parameter for it, but the server
  // reads the token from `ApiKey` on any route, case-insensitively: 12.2
  // answered /Users/Me?ApiKey= and ?apikey= with 200, and ?api_key= (the
  // 10.x spelling) with 401.
  '*': {'apikey': 'query-string token for URLs opened by a player (verified)'},
  // /universal copies its whole query into the HLS variant URL it answers
  // with (verified on 12.2: a PlaySessionId sent here comes back in
  // main.m3u8?…&PlaySessionId=…), and that route reads both.
  // Jellyfin 13.0 declares vttTimestampMapMpegts on the three subtitle
  // routes (the MPEG-TS value of the WebVTT X-TIMESTAMP-MAP header); the
  // 12.x routes ignore a parameter they do not know. Sent only when the
  // caller passes it.
  'GET /Videos/{routeItemId}/{routeMediaSourceId}/Subtitles/{routeIndex}/Stream.{routeFormat}':
      {'vtttimestampmapmpegts': 'declared by Jellyfin 13.0, ignored by 12.x'},
  'GET /Videos/{routeItemId}/{routeMediaSourceId}/Subtitles/{routeIndex}/{routeStartPositionTicks}/Stream.{routeFormat}':
      {'vtttimestampmapmpegts': 'declared by Jellyfin 13.0, ignored by 12.x'},
  'GET /Videos/{itemId}/{mediaSourceId}/Subtitles/{index}/subtitles.m3u8': {
    'vtttimestampmapmpegts': 'declared by Jellyfin 13.0, ignored by 12.x',
  },
  'GET /Audio/{itemId}/universal': {
    'playsessionid': 'forwarded to main.m3u8, which reads it (verified)',
    'breakonnonkeyframes': 'forwarded to main.m3u8 (verified)',
  },
};

void main() {
  final routes = loadSpecRoutes();

  test('every request a sub-API sends is in the pinned spec', () async {
    final calls = await callEverySubApi();
    final violations = <String>{};
    for (final SpecCall(:name, :method, :uri) in calls.sent) {
      final route = matchRoute(routes, uri.path, method);
      if (route == null) {
        violations.add('$name: ${uri.path} is not a route in the spec');
        continue;
      }
      final declared = route.paramsByMethod[method];
      if (declared == null) {
        violations.add(
          '$name: $method ${route.path} — the spec has '
          '${route.paramsByMethod.keys.join('/')}',
        );
        continue;
      }
      final allowed = {
        ...?_allowedExtras['*']?.keys,
        ...?_allowedExtras['$method ${route.path}']?.keys,
      };
      for (final q in uri.queryParametersAll.keys) {
        if (q == freeFormKey) continue; // `params`, sent verbatim
        final k = q.toLowerCase();
        if (!declared.contains(k) && !allowed.contains(k)) {
          violations.add(
            '$name: $method ${route.path} sends "$q", '
            'which the route does not declare',
          );
        }
      }
    }

    expect(violations, isEmpty, reason: violations.join('\n'));
    expect(calls.uncalled, isEmpty, reason: 'every method must be exercised');
    expect(
      skippedMethods.keys.toSet().difference(calls.skippedSeen),
      isEmpty,
      reason: 'skippedMethods names methods that no longer exist',
    );
    expect(calls.sent.length, greaterThan(1000));
  });
}
