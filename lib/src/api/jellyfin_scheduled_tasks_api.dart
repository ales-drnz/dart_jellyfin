// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
library;

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import 'jellyfin_query_helpers.dart';
import 'jellyfin_url_helpers.dart';

/// `/ScheduledTasks` — server background tasks (library scan,
/// thumbnail generation, cleanup, …).
///
/// Wraps the `ScheduledTasks` OpenAPI tag (5 operations). Admin only.
///
/// {@category System}
class JellyfinScheduledTasksApi {
  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinScheduledTasksApi(this._http);

  /// `GET /ScheduledTasks` — list every task, with current state
  /// (last run, current progress, triggers).
  Future<List<JellyfinScheduledTask>> list({bool? isHidden, bool? isEnabled}) {
    final qp = <String, Object?>{
      'isHidden': ?isHidden,
      'isEnabled': ?isEnabled,
    };
    return _http.requestJson(
      '/ScheduledTasks',
      queryParameters: qp,
      listOf(JellyfinScheduledTask.fromJson),
    );
  }

  /// `GET /ScheduledTasks/{taskId}` — one task's full status; `null`
  /// when there is no such task (a `404`).
  Future<JellyfinScheduledTask?> byId({required String taskId}) async =>
      _http.requestJsonOrNull(
        '/ScheduledTasks/${seg(taskId)}',
        objectOf(JellyfinScheduledTask.fromJson),
      );

  /// `POST /ScheduledTasks/{taskId}/Triggers` — replace the task's
  /// triggers (cron-like schedule definitions).
  Future<void> updateTriggers({
    required String taskId,
    required List<Map<String, Object?>> triggers,
  }) async {
    await _http.request<void>(
      '/ScheduledTasks/${seg(taskId)}/Triggers',
      method: 'POST',
      data: triggers,
    );
  }

  /// `POST /ScheduledTasks/Running/{taskId}` — start the task now.
  Future<void> start({required String taskId}) async {
    await _http.request<void>(
      '/ScheduledTasks/Running/${seg(taskId)}',
      method: 'POST',
    );
  }

  /// `DELETE /ScheduledTasks/Running/{taskId}` — stop a currently
  /// running task.
  Future<void> stop({required String taskId}) async {
    await _http.request<void>(
      '/ScheduledTasks/Running/${seg(taskId)}',
      method: 'DELETE',
    );
  }
}
