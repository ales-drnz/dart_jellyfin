// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

import 'dart:async';
import 'dart:io';

import '../jellyfin_client.dart';
import '../jellyfin_error_type.dart';
import '../jellyfin_exception.dart';
import 'cancel_token.dart';
import 'client_session.dart';
import 'response.dart';

/// Downloads straight to disk.
///
/// {@category Events and downloads}
extension JellyfinDownload on JellyfinClient {
  /// Streams [url] into the file at [path] and returns its size in bytes.
  ///
  /// The body is written as it arrives, at the pace the disk takes it — a
  /// whole track never sits in memory — to a temporary file next to
  /// [path], renamed to [path] only once complete. A failure, a stall past
  /// the receive timeout or a cancellation through [cancelToken] throws a
  /// [JellyfinException] (of type [JellyfinErrorType.cancelled] for a
  /// cancellation); whatever was at [path] before is left as it was.
  ///
  /// Without [resume] the temporary file is removed on failure, and two
  /// downloads to the same [path] never share one.
  ///
  /// With [resume] the temporary file is `<path>.part`, and a failure or a
  /// cancellation that is not the server's answer keeps it: the next call
  /// with [resume] asks for the rest only (`Range`, with `If-Range` so a
  /// file changed on the server meanwhile is sent whole again) and
  /// appends it. A range whose `ETag` or `Last-Modified` is not the
  /// part's is not appended: a server can send the range even when
  /// `If-Range` names another version. A server that answers with the
  /// whole file, a range of another version, or a part kept
  /// without the server's `ETag` or `Last-Modified`, starts it over. An
  /// error status from the server removes the part. Only one resumable
  /// download to a [path] at a time. When another user has signed in
  /// meanwhile it does not start over but fails: with the server's `416`,
  /// or with an error of type [JellyfinErrorType.state]. A user who changes
  /// before the file is asked for ends any download that way.
  ///
  /// When the server sends only a part of the rest, a resumed download
  /// keeps it and fails with [JellyfinErrorType.connection]: call again to go
  /// on.
  ///
  /// [onProgress] is called with the bytes of the file so far — a resumed
  /// download starts from the part's size — and the file's size when the
  /// server sent a `Content-Length` (never for a gzip body, whose length
  /// on the wire is not the file's). It is called after each chunk, or,
  /// with [progressInterval], after the first one, then at most once per
  /// interval, and once more at the end.
  Future<int> downloadToFile(
    String url,
    String path, {
    Map<String, Object?>? queryParameters,
    bool absoluteUrl = true,
    JellyfinCancelToken? cancelToken,
    void Function(int received, int? total)? onProgress,
    Duration? progressInterval,
    bool resume = false,
  }) async {
    final session = sessionOf(this);
    final File part;
    final File? validatorFile = resume ? File('$path.part.validator') : null;
    var offset = 0;
    String? validator;
    try {
      if (resume) {
        part = File('$path.part');
        await part.parent.create(recursive: true);
        if (part.existsSync()) {
          validator = await _readText(validatorFile!);
          offset = validator == null ? 0 : await part.length();
        }
      } else {
        part = await _createPart(path);
      }
    } on FileSystemException catch (e, st) {
      throw JellyfinException(
        'Cannot write $path: ${e.message}',
        type: JellyfinErrorType.state,
        path: url,
        cause: e,
        stackTrace: st,
      );
    }
    IOSink? sink;
    JellyfinStreamedResponse? unread;
    try {
      // The disk was waited for: this must not go out as the next user.
      if (sessionOf(this) != session) {
        throw JellyfinException(
          'The user changed before the file was asked for',
          type: JellyfinErrorType.state,
          path: url,
        );
      }
      final JellyfinStreamedResponse res;
      try {
        res = await requestStream(
          url,
          queryParameters: queryParameters,
          absoluteUrl: absoluteUrl,
          cancelToken: cancelToken,
          extraHeaders: resume
              ? {
                  // A range counts bytes of the file, not of a gzip body.
                  'Accept-Encoding': 'identity',
                  if (offset > 0) 'Range': 'bytes=$offset-',
                  if (offset > 0) 'If-Range': validator!,
                }
              : null,
        );
      } on JellyfinException catch (e) {
        // The part is already whole, or longer than the file now is.
        if (offset > 0 && e.statusCode == 416) {
          await part.delete().catchError((Object _) => part);
          await validatorFile?.delete().catchError((Object _) => validatorFile);
          if (sessionOf(this) != session) rethrow;
          return await downloadToFile(
            url,
            path,
            queryParameters: queryParameters,
            absoluteUrl: absoluteUrl,
            cancelToken: cancelToken,
            onProgress: onProgress,
            progressInterval: progressInterval,
            resume: true,
          );
        }
        rethrow;
      }
      unread = res;
      final now = _validatorOf(res.headers);
      if (offset > 0 &&
          res.statusCode == 206 &&
          now != null &&
          now != validator) {
        // The server sent a range of another version: it ignored If-Range
        // (PMS does). The part cannot be continued.
        await res.stream.listen(null).cancel();
        await part.delete().catchError((Object _) => part);
        await validatorFile?.delete().catchError((Object _) => validatorFile);
        if (sessionOf(this) != session) {
          throw JellyfinException(
            'The file changed on the server, and the user changed before it '
            'could be asked for again',
            type: JellyfinErrorType.state,
            path: url,
          );
        }
        return await downloadToFile(
          url,
          path,
          queryParameters: queryParameters,
          absoluteUrl: absoluteUrl,
          cancelToken: cancelToken,
          onProgress: onProgress,
          progressInterval: progressInterval,
          resume: true,
        );
      }
      final appending =
          offset > 0 &&
          res.statusCode == 206 &&
          _rangeStart(res.headers['content-range']) == offset;
      final start = _rangeStart(res.headers['content-range']);
      if (res.statusCode == 206 &&
          start != offset &&
          (offset > 0 || start != null)) {
        throw JellyfinException(
          'The server sent a range that does not start at $offset: '
          '${res.headers['content-range']}',
          type: JellyfinErrorType.parse,
          statusCode: res.statusCode,
          path: url,
        );
      }
      if (!appending) offset = 0;
      // Before the new version is noted: bytes of the old one must never
      // sit under it, or a later call would continue them.
      if (resume && !appending && part.existsSync()) await part.delete();
      if (validatorFile != null) {
        final next = now;
        if (next == null) {
          await validatorFile.delete().catchError((Object _) => validatorFile);
        } else {
          await validatorFile.writeAsString(next, flush: true);
        }
      }
      // What a range leaves out only its header tells: its length is that
      // of the piece.
      final whole = res.statusCode == 206
          ? _rangeTotal(res.headers['content-range'])
          : null;
      final total =
          whole ??
          (res.contentLength == null ? null : offset + res.contentLength!);
      var received = offset;
      var reported = -1;
      final clock = Stopwatch()..start();
      Duration? lastAt;
      void report() {
        reported = received;
        onProgress!(received, total);
      }

      sink = part.openWrite(mode: appending ? FileMode.append : FileMode.write);
      // addStream pauses the body while the disk catches up.
      await sink.addStream(
        res.stream.map((chunk) {
          received += chunk.length;
          if (onProgress != null) {
            if (progressInterval == null) {
              report();
            } else if (lastAt == null ||
                clock.elapsed - lastAt! >= progressInterval) {
              lastAt = clock.elapsed;
              report();
            }
          }
          return chunk;
        }),
      );
      await sink.flush();
      await sink.close();
      if (onProgress != null && reported != received) report();
      if (whole != null && received != whole) {
        throw JellyfinException(
          'The server sent only a part of the rest: $received bytes of $whole',
          type: JellyfinErrorType.connection,
          path: url,
        );
      }
      // The last bytes may have been here already when it was cancelled.
      if (isCancelled(this, cancelToken)) {
        throw JellyfinException(
          'Request cancelled',
          type: JellyfinErrorType.cancelled,
          path: url,
        );
      }
      await part.rename(path);
      await validatorFile?.delete().catchError((Object _) => validatorFile);
      return received;
    } catch (e, st) {
      if (unread != null) _drop(unread);
      await sink?.close().catchError((Object _) {});
      // A resumable part outlives a dropped connection or a cancellation,
      // not an answer of the server's.
      if (!resume || (e is JellyfinException && e.statusCode != null)) {
        await part.delete().catchError((Object _) => part);
        await validatorFile?.delete().catchError((Object _) => validatorFile);
      }
      if (e is JellyfinException) rethrow;
      throw JellyfinException(
        'Download to $path failed: $e',
        path: url,
        cause: e,
        stackTrace: st,
      );
    }
  }
}

/// The text of [file], or `null` when it is missing, empty or unreadable.
Future<String?> _readText(File file) async {
  try {
    final text = (await file.readAsString()).trim();
    return text.isEmpty ? null : text;
  } on FileSystemException {
    return null;
  }
}

/// What a later `If-Range` can name: a strong `ETag` (a weak one is not
/// allowed there), else `Last-Modified`.
String? _validatorOf(Map<String, String> headers) {
  final etag = headers['etag'];
  if (etag != null && etag.isNotEmpty && !etag.startsWith('W/')) return etag;
  final modified = headers['last-modified'];
  return modified == null || modified.isEmpty ? null : modified;
}

/// Closes the connection of [response] when its body was never listened
/// to: left alone, it would stay open and count against the limit.
void _drop(JellyfinStreamedResponse response) {
  try {
    response.stream.listen(null).cancel().ignore();
    // A stream does not tell in advance whether it can be listened to.
    // ignore: avoid_catching_errors
  } on StateError {
    // Somebody did listen, and closed it.
  }
}

/// The size of the whole file in a `Content-Range: bytes 5-9/10`, or
/// `null` when the server does not know it (`*`).
int? _rangeTotal(String? contentRange) {
  final match = RegExp(r'/(\d+)\s*$').firstMatch(contentRange ?? '');
  return match == null ? null : int.tryParse(match[1]!);
}

/// The first byte of a `Content-Range: bytes first-last/size`, or `null`.
int? _rangeStart(String? contentRange) {
  final match = RegExp(r'^bytes (\d+)-').firstMatch(contentRange ?? '');
  return match == null ? null : int.tryParse(match[1]!);
}

/// Creates a temporary file next to [path], unique to this download.
Future<File> _createPart(String path) async {
  final target = File(path);
  await target.parent.create(recursive: true);
  for (var i = 0; ; i++) {
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final part = File('$path.$stamp${i == 0 ? '' : '-$i'}.part');
    try {
      await part.create(exclusive: true);
      return part;
    } on PathExistsException {
      if (i >= 100) rethrow;
    }
  }
}
