// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

@TestOn('vm')
library;

import 'package:test/test.dart';

import '_helpers/spec_coverage.dart';
import '_helpers/spec_watchdog.dart';

/// Two checks on the pinned Jellyfin OpenAPI document
/// (`docs/jellyfin-openapi-stable.json`):
///
/// 1. **Local coverage**, on every `dart test`, offline: the operations
///    no typed wrapper in `lib/src/api/` references are exactly
///    [jellyfinOperationsLeftOut]. One more fails: a wrapper went missing,
///    or the pinned document gained a route nobody wrapped or listed.
/// 2. **Upstream drift**, tagged `network` and skipped by default: fetches
///    the latest document from api.jellyfin.org and fails, naming them,
///    when it has operations the pinned one lacks or the other way round.
///    Run it with `dart test -P network test/spec_drift_watchdog_test.dart`;
///    CI does on a schedule, so a red weekly run means the pinned document
///    is due for a refresh.
///    Parameters, fields and enum values that differ are printed as a
///    warning and do not fail it.
void main() {
  test('every operation without a wrapper is listed with its reason', () {
    final cov = computeJellyfinLocalCoverage();
    final uncovered = jellyfinUncoveredOperations().toSet();
    // ignore: avoid_print
    print(
      'ℹ Local static coverage: ${cov.matched}/${cov.total} spec '
      'operations referenced in lib/src/api/ (approximate).',
    );

    // The pinned document is read from disk. Far fewer operations than
    // it holds means it is truncated or its structure changed.
    expect(
      cov.total,
      greaterThan(300),
      reason: 'the pinned Jellyfin spec parsed to too few operations',
    );
    final listed = jellyfinOperationsLeftOut.keys.toSet();
    expect(
      uncovered.difference(listed),
      isEmpty,
      reason:
          'operations of the pinned spec that no typed wrapper references: '
          'wrap them, or list them with a reason in '
          'jellyfinOperationsLeftOut (test/_helpers/spec_coverage.dart)',
    );
    expect(
      listed.difference(uncovered),
      isEmpty,
      reason:
          'listed in jellyfinOperationsLeftOut, but a wrapper covers them '
          'now or the pinned spec no longer has them: remove them',
    );
  });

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
