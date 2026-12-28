// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

@TestOn('vm')
library;

import 'package:test/test.dart';

import '_helpers/spec_watchdog.dart';

/// Upstream drift, tagged `network` and skipped by default: fetches the
/// latest document from api.jellyfin.org and fails, naming them, when it has
/// operations the pinned one (`docs/jellyfin-openapi-stable.json`) lacks or
/// the other way round. Run it with
/// `dart test -P network test/spec_drift_watchdog_test.dart`; CI does on a
/// schedule, so a red weekly run means the pinned document is due for a
/// refresh. Parameters, fields and enum values that differ are printed as a
/// warning and do not fail it.
///
/// That the wrappers cover the pinned document is `spec_coverage_test.dart`.
void main() {
  test(
    'the pinned spec has the operations of the upstream one',
    () async {
      final report = await runJellyfinSpecWatchdog();
      // ignore: avoid_print
      print(report.render());
      expect(report.pinnedCount, greaterThan(300));
      const reason =
          'api.jellyfin.org differs from docs/jellyfin-openapi-stable.json: '
          'refresh the pinned document, then wrap or list the new routes';
      expect(report.added, isEmpty, reason: reason);
      expect(report.removed, isEmpty, reason: reason);
    },
    tags: 'network',
    timeout: const Timeout(Duration(seconds: 30)),
  );
}
