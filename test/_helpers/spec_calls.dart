// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// Calls every public method of every sub-API through `dart:mirrors`, and
/// matches what it sends to the routes of the pinned OpenAPI document.
/// Shared by `spec_contract_test.dart` (nothing the document does not have
/// is sent) and `spec_coverage_test.dart` (everything it has can be sent).
library;

import 'dart:convert';
import 'dart:io';
// Dart 3.14 deprecates dart:mirrors. These tests walk every sub-API method
// by reflection and run on the VM only; nothing in lib/ uses mirrors.
// ignore: deprecated_member_use
import 'dart:mirrors';
import 'dart:typed_data';

import 'package:dart_jellyfin/dart_jellyfin.dart';

import 'capturing_client.dart';
import 'spec_gaps.dart';

/// Methods not called, with why.
const skippedMethods = <String, String>{
  // Opens a WebSocket, not an HTTP request.
  'JellyfinNotificationsApi.connect': 'WebSocket',
  'JellyfinNotificationsApi.send': 'WebSocket',
  'JellyfinNotificationsApi.startSessions': 'WebSocket',
  'JellyfinNotificationsApi.stopSessions': 'WebSocket',
  'JellyfinNotificationsApi.startScheduledTasks': 'WebSocket',
  'JellyfinNotificationsApi.stopScheduledTasks': 'WebSocket',
  'JellyfinNotificationsApi.startActivityLog': 'WebSocket',
  'JellyfinNotificationsApi.stopActivityLog': 'WebSocket',
  'JellyfinNotificationsApi.close': 'WebSocket',
};

final class SpecRoute {
  final String path;
  final RegExp pattern;
  final int literals;
  final Map<String, Set<String>> paramsByMethod;

  SpecRoute(this.path, this.pattern, this.literals, this.paramsByMethod);
}

/// The pinned 12.x document plus the routes it hides but servers still
/// serve (HLS playlists and segments, a few obsolete endpoints): those come
/// from the 10.11.6 document, kept in
/// `test/fixtures/spec/jellyfin-hidden-routes.json`. It keeps only the
/// routes a 12.2 server still has — probed with a GET, which an unknown
/// route answers with an empty 404 and a POST- or DELETE-only route with
/// 405 — so it cannot hide a call to a route 12.x removed.
List<SpecRoute> loadSpecRoutes() {
  final spec =
      jsonDecode(File('docs/jellyfin-openapi-stable.json').readAsStringSync())
          as Map<String, Object?>;
  final routes = <SpecRoute>[];
  (spec['paths']! as Map<String, Object?>).forEach((path, ops) {
    final byMethod = <String, Set<String>>{};
    (ops! as Map<String, Object?>).forEach((method, op) {
      if (op is! Map<String, Object?>) return;
      byMethod[method.toUpperCase()] = {
        for (final p in (op['parameters'] as List<Object?>?) ?? const [])
          if (p is Map<String, Object?> && p['in'] == 'query')
            (p['name']! as String).toLowerCase(),
      };
    });
    routes.add(_route(path, byMethod));
  });
  final hidden =
      jsonDecode(
            File(
              'test/fixtures/spec/jellyfin-hidden-routes.json',
            ).readAsStringSync(),
          )
          as Map<String, Object?>;
  (hidden['routes']! as Map<String, Object?>).forEach((path, ops) {
    routes.add(
      _route(path, {
        for (final e in (ops! as Map<String, Object?>).entries)
          e.key: {
            for (final p in e.value! as List<Object?>)
              (p! as String).toLowerCase(),
          },
      }),
    );
  });
  return routes;
}

SpecRoute _route(String path, Map<String, Set<String>> byMethod) {
  // A placeholder can be a whole segment ({itemId}) or part of one
  // ({segmentId}.{container}).
  final regex = path
      .split('/')
      .map(
        (s) => s
            .split(RegExp(r'(\{[^}]+\})'))
            .map(RegExp.escape)
            .join()
            .toLowerCase(),
      )
      .join('/');
  final pattern = RegExp(
    '^${path.toLowerCase().split('/').map((s) => s.replaceAllMapped(RegExp(r'\{[^}]+\}'), (_) => '\u0000')).map((s) => s.split('\u0000').map(RegExp.escape).join('[^/]+')).join('/')}\$',
  );
  assert(regex.isNotEmpty);
  return SpecRoute(
    path,
    pattern,
    path.split('/').where((s) => !s.contains('{')).length,
    byMethod,
  );
}

/// The most specific route matching [path], preferring one that documents
/// [method] (`/Items/{id}/RemoteSearch/Subtitles/{language}` and
/// `…/{subtitleId}` share a shape and differ by method).
SpecRoute? matchRoute(List<SpecRoute> routes, String path, String method) {
  final lower = path.toLowerCase();
  SpecRoute? best;
  int score(SpecRoute r) =>
      r.literals * 2 + (r.paramsByMethod.containsKey(method) ? 1 : 0);
  for (final r in routes) {
    if (!r.pattern.hasMatch(lower)) continue;
    if (best == null || score(r) > score(best)) best = r;
  }
  return best;
}

/// The key of the one entry every stand-in map carries. In a body it marks
/// an object whose fields are the caller's: any of them can be sent.
const freeFormKey = 'freeFormKey';

/// Arguments that must not be the generic stand-in, per method.
const _overrides = <String, Map<Symbol, Object?>>{
  // Sent only for a progressive conversion: HLS refuses it.
  'JellyfinAudioApi.universalStreamUrl': {#transcodingProtocol: 'http'},
};

/// A stand-in value for a parameter of [type], or `#skip` when there is
/// none (the parameter is then left out if it may be).
Object? _value(TypeMirror type, String name, [Object? defaultValue]) {
  if (name == 'extraHeaders') return #skip;
  if (type is! ClassMirror) return #skip;
  final t = type.reflectedType;
  if (t == String) {
    // images.url validates its colour.
    if (name == 'backgroundColor') return '000000';
    return name.toLowerCase().contains('date') ? '2026-01-01' : 'x';
  }
  if (t == int) return 1;
  if (t == double || t == num) return 1.5;
  // A flag may be sent only where it differs from its default.
  if (t == bool) return defaultValue != true;
  if (t == Duration) return const Duration(seconds: 1);
  if (t == DateTime) return DateTime.utc(2026);
  if (t == Uint8List) return Uint8List.fromList([1]);
  if (t == JellyfinCancelToken) return #skip;
  if (type.isEnum) {
    return (type.getField(#values).reflectee as List<Object?>).first;
  }
  if (type.simpleName == #List) {
    final arg = type.typeArguments.single;
    final inner = _value(arg, name);
    return inner == #skip ? #skip : _list(arg, inner);
  }
  if (type.simpleName == #Map) {
    final v = (type.typeArguments.last as ClassMirror).reflectedType;
    return v == String
        ? <String, String>{freeFormKey: 'x'}
        : <String, Object?>{freeFormKey: 'x'};
  }
  return _filled(type);
}

/// An object of [type] with every argument of its constructor filled, so
/// all the options it can hold are sent.
Object? _filled(ClassMirror type) {
  final constructor = type.declarations.values
      .whereType<MethodMirror>()
      .where((m) => m.isConstructor && m.constructorName == Symbol.empty)
      .firstOrNull;
  if (constructor == null || type.isAbstract) return #skip;
  final positional = <Object?>[];
  final named = <Symbol, Object?>{};
  for (final p in constructor.parameters) {
    final v = _argument(p);
    if (v == #skip) {
      if (!p.isOptional) return #skip;
      continue;
    }
    if (p.isNamed) {
      named[p.simpleName] = v;
    } else {
      positional.add(v);
    }
  }
  return type.newInstance(Symbol.empty, positional, named).reflectee;
}

/// A typed one-element list, so `List<String>` parameters accept it.
Object _list(TypeMirror arg, Object? element) =>
    ((reflectType(List, [(arg as ClassMirror).reflectedType]) as ClassMirror)
            .newInstance(#filled, [1, element], {#growable: true})
            .reflectee)
        as Object;

bool _deprecated(DeclarationMirror d) =>
    d.metadata.any((m) => m.reflectee is Deprecated);

/// One request a sub-API sent, or one URL it built.
final class SpecCall {
  /// `JellyfinItemsApi.list`.
  final String name;

  /// HTTP method.
  final String method;

  /// Where it went.
  final Uri uri;

  /// The JSON body, or `null` without one.
  final Object? json;

  /// Whether it had a body, JSON or not.
  final bool hasBody;

  SpecCall(this.name, this.method, this.uri, this.json, {this.hasBody = false});
}

/// What [callEverySubApi] found.
final class SpecCalls {
  /// Every request, of every method.
  final List<SpecCall> sent = [];

  /// The methods that sent nothing, with why.
  final List<String> uncalled = [];

  /// The entries of [skippedMethods] that name a method.
  final Set<String> skippedSeen = {};
}

/// The value to pass for [p].
Object? _argument(ParameterMirror p) => _value(
  p.type,
  MirrorSystem.getName(p.simpleName),
  p.hasDefaultValue ? p.defaultValue?.reflectee : null,
);

/// Calls each method with every optional argument filled, then once
/// without each of them: some arguments choose the route, or replace each
/// other. A flag is passed the opposite of its default, so all of it is done
/// again with the flags left out.
Future<SpecCalls> callEverySubApi() async {
  final out = SpecCalls();
  final adapter = CapturingAdapter();
  // A client for each call: playlist writes delay the ones after them.
  InstanceMirror fresh(Symbol api) => reflect(
    capturingClient(adapter, jsonIsolateThreshold: 1 << 30),
  ).getField(api);
  final apis = reflectClass(JellyfinClient).declarations.values
      .whereType<VariableMirror>()
      .where((v) => !v.isPrivate && !v.isStatic)
      .map((v) => v.simpleName)
      .where(
        (n) => MirrorSystem.getName(fresh(n).type.simpleName).endsWith('Api'),
      );
  for (final field in apis) {
    final api = fresh(field).type;
    final apiName = MirrorSystem.getName(api.simpleName);
    final methods = api.instanceMembers.values.where(
      (m) =>
          m.isRegularMethod &&
          !m.isPrivate &&
          !m.isOperator &&
          !_deprecated(m) &&
          (m.owner as ClassMirror?)?.reflectedType != Object,
    );
    for (final m in methods) {
      final name = '$apiName.${MirrorSystem.getName(m.simpleName)}';
      if (skippedMethods.containsKey(name)) {
        out.skippedSeen.add(name);
        continue;
      }
      final positional = <Object?>[];
      final named = <Symbol, Object?>{};
      final optional = <Symbol>[];
      final flags = <Symbol>{};
      var callable = true;
      for (final p in m.parameters) {
        if (_deprecated(p)) continue;
        final v = _overrides[name]?[p.simpleName] ?? _argument(p);
        if (v == #skip) {
          if (!p.isOptional) callable = false;
          continue;
        }
        if (p.isNamed) {
          named[p.simpleName] = v;
          if (p.isOptional) {
            optional.add(p.simpleName);
            if (v is bool) flags.add(p.simpleName);
          }
        } else {
          positional.add(v);
        }
      }
      if (!callable) {
        out.uncalled.add(name);
        continue;
      }
      final seen = out.sent.length;
      Object? failure;
      for (final without in [
        const <Symbol>{},
        for (final o in optional) {o},
        // With the flags at their defaults.
        if (flags.isNotEmpty) ...[
          flags,
          for (final o in optional) {o, ...flags},
        ],
      ]) {
        final before = adapter.requests.length;
        Object? result;
        try {
          result = fresh(field).invoke(
            m.simpleName,
            positional,
            {...named}..removeWhere((k, _) => without.contains(k)),
          );
          result = (result as InstanceMirror).reflectee;
          if (result is Future) await result;
          if (result is Stream) await result.first;
        } catch (e) {
          // The canned answer fits few endpoints; only the request matters.
          failure = e;
        }
        final url = switch (result) {
          final String s => s,
          (final String s, _) => s,
          _ => '',
        };
        out.sent.addAll([
          for (final r in adapter.requests.skip(before))
            SpecCall(
              name,
              r.method,
              r.uri,
              _json(r.body),
              hasBody: r.body.isNotEmpty,
            ),
          if (url.startsWith('http'))
            SpecCall(name, 'GET', Uri.parse(url), null),
        ]);
      }
      if (out.sent.length == seen) {
        out.uncalled.add('$name (sent nothing: $failure)');
      }
    }
  }
  return out;
}

Object? _json(Uint8List body) {
  try {
    return jsonDecode(utf8.decode(body));
  } on FormatException {
    return null;
  }
}

final Map<String, Object?> _spec =
    jsonDecode(File('docs/jellyfin-openapi-stable.json').readAsStringSync())
        as Map<String, Object?>;

/// Every operation of the pinned document and of the hidden routes, by
/// `METHOD /route`. A `HEAD` is the `GET` without its answer, and is left
/// out.
Map<String, SpecOperation> loadSpecOperations() {
  final out = <String, SpecOperation>{};
  (_spec['paths']! as Map<String, Object?>).forEach((path, operations) {
    (operations! as Map<String, Object?>).forEach((method, operation) {
      if (method == 'head' || operation is! Map<String, Object?>) return;
      final content =
          (operation['requestBody'] as Map<String, Object?>?)?['content']
              as Map<String, Object?>?;
      final json = content?['application/json'] as Map<String, Object?>?;
      out['${method.toUpperCase()} $path'] = SpecOperation(
        parameters: {
          for (final p in operation['parameters'] as List<Object?>? ?? const [])
            if (p case {'in': 'query', 'name': final String name}) name,
        },
        body: json?['schema'] as Map<String, Object?>?,
        takesBody: content != null,
      );
    });
  });
  for (final route in loadSpecRoutes()) {
    route.paramsByMethod.forEach((method, parameters) {
      if (method == 'HEAD') return;
      out['$method ${route.path}'] ??= SpecOperation(parameters: parameters);
    });
  }
  return out;
}

/// The schema a `$ref` of the pinned document names.
Map<String, Object?> resolveSpecRef(String ref) {
  Object? at = _spec;
  for (final part in ref.split('/').skip(1)) {
    at = (at! as Map<String, Object?>)[part];
  }
  return at! as Map<String, Object?>;
}

/// [calls] by the operation each one reached.
Map<String, SentToOperation> sentTo(SpecCalls calls) {
  final routes = loadSpecRoutes();
  final out = <String, SentToOperation>{};
  for (final call in calls.sent) {
    final route = matchRoute(routes, call.uri.path, call.method);
    if (route == null) continue;
    final at = out['${call.method} ${route.path}'] ??= SentToOperation();
    at.parameters.addAll(
      call.uri.queryParametersAll.keys.map((k) => k.toLowerCase()),
    );
    if (call.json != null) at.bodies.add(call.json);
    at.sentBody |= call.hasBody;
  }
  return out;
}
