// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// Lenient readers for the JSON Jellyfin sends, shared by every model. Not
/// exported.
///
/// Each takes whatever arrived and answers `null` (or an empty list or
/// map) for anything it cannot read, so one odd field never fails a whole
/// page.
library;

export 'transport/raw_json.dart';

/// A string, or the [Object.toString] of a number or a boolean. A JSON
/// object or array is not a string: `null`.
String? asString(Object? v) => switch (v) {
  null || Map() || Iterable() => null,
  _ => '$v',
};

/// A boolean; `null` for anything else.
bool? asBool(Object? v) => v is bool ? v : null;

/// An int, from an int, a double (truncated) or a numeric string.
int? asInt(Object? v) => switch (v) {
  int() => v,
  double() => v.toInt(),
  String() => int.tryParse(v),
  _ => null,
};

/// A double, from a double, an int or a numeric string.
double? asDouble(Object? v) => switch (v) {
  double() => v,
  int() => v.toDouble(),
  String() => double.tryParse(v),
  _ => null,
};

/// An ISO-8601 timestamp, in UTC. `0001-01-01T00:00:00Z` — what .NET
/// sends for a date that was never set (`DateTime.MinValue`) — is `null`.
DateTime? asUtcDateTime(Object? v) {
  final parsed = v is String
      ? isoUtcFast(v) ?? DateTime.tryParse(v)?.toUtc()
      : null;
  return parsed == null || parsed.year <= 1 ? null : parsed;
}

/// `YYYY-MM-DDTHH:MM:SS[.fraction]Z` (a space instead of the `T` too) as a
/// UTC [DateTime], read without the general parser: the shape servers send,
/// about ten times faster than [DateTime.tryParse]. `null` for any other
/// shape, or a field out of range, for the caller to hand to
/// [DateTime.tryParse]. A fraction past microseconds is cut off, as
/// [DateTime.parse] does.
DateTime? isoUtcFast(String s) {
  final n = s.length;
  if (n < 20 ||
      s.codeUnitAt(n - 1) != 0x5A || // Z
      s.codeUnitAt(4) != 0x2D || // -
      s.codeUnitAt(7) != 0x2D ||
      (s.codeUnitAt(10) != 0x54 && s.codeUnitAt(10) != 0x20) || // T or space
      s.codeUnitAt(13) != 0x3A || // :
      s.codeUnitAt(16) != 0x3A) {
    return null;
  }
  final year = _digits(s, 0, 4);
  final month = _digits(s, 5, 2);
  final day = _digits(s, 8, 2);
  final hour = _digits(s, 11, 2);
  final minute = _digits(s, 14, 2);
  final second = _digits(s, 17, 2);
  if (year < 0 ||
      month < 1 ||
      month > 12 ||
      day < 1 ||
      day > 31 ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59 ||
      second < 0 ||
      second > 59) {
    return null;
  }
  var micros = 0;
  if (n > 20) {
    if (s.codeUnitAt(19) != 0x2E || n == 21) return null; // .
    var scale = 100000;
    for (var i = 20; i < n - 1; i++) {
      final c = s.codeUnitAt(i) - 0x30;
      if (c < 0 || c > 9) return null;
      micros += c * scale;
      scale ~/= 10;
    }
  }
  final date = DateTime.utc(year, month, day, hour, minute, second, 0, micros);
  // 31 February and the like roll over in DateTime.utc: leave them to the
  // general parser.
  return date.day == day ? date : null;
}

/// `YYYY-MM-DD` as UTC midnight, read without the general parser; `null`
/// for any other shape or a field out of range.
DateTime? isoDateFast(String s) {
  if (s.length != 10 || s.codeUnitAt(4) != 0x2D || s.codeUnitAt(7) != 0x2D) {
    return null;
  }
  final year = _digits(s, 0, 4);
  final month = _digits(s, 5, 2);
  final day = _digits(s, 8, 2);
  if (year < 0 || month < 1 || month > 12 || day < 1 || day > 31) return null;
  final date = DateTime.utc(year, month, day);
  return date.day == day ? date : null;
}

/// The [count] decimal digits of [s] at [start] as a number; -1 when one
/// is not a digit.
int _digits(String s, int start, int count) {
  var value = 0;
  for (var i = start; i < start + count; i++) {
    final c = s.codeUnitAt(i) - 0x30;
    if (c < 0 || c > 9) return -1;
    value = value * 10 + c;
  }
  return value;
}

/// A length or position in ticks (100 ns each) as a [Duration].
Duration? asTicksDuration(int? ticks) =>
    ticks == null ? null : Duration(microseconds: ticks ~/ 10);

/// A JSON object, or an empty map for anything else.
Map<String, Object?> asObject(Object? v) =>
    v is Map<String, Object?> ? v : const <String, Object?>{};

/// The strings of a JSON array; anything else in it is skipped.
List<String> asStringList(Object? v) => [
  if (v is List)
    for (final e in v)
      if (e is String) e,
];

/// The objects of a JSON array, each read by [parser]; anything else in it
/// is skipped.
List<T> asObjectList<T>(Object? v, T Function(Map<String, Object?>) parser) => [
  if (v is List)
    for (final e in v)
      if (e is Map<String, Object?>) parser(e),
];

/// The string [field] of each object of a JSON array (`Genres` as
/// `[{Name: …}]` → names).
List<String> fieldStrings(Object? v, String field) => [
  if (v is List)
    for (final e in v)
      if (e is Map<String, Object?> && e[field] is String) e[field] as String,
];

/// The string-to-string entries of a JSON object.
Map<String, String> asStringMap(Object? v) => {
  if (v is Map)
    for (final MapEntry(:key, :value) in v.entries)
      if (key is String && value is String) key: value,
};
