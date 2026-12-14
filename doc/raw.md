For a route the sub-APIs do not cover, call it directly. These calls use
the same HTTP client, headers, retry policy and `JellyfinException`
translation as the sub-APIs.

## Raw request

```dart
final response = await jellyfin.request<Map<String, Object?>>(
  '/Items',
  queryParameters: {
    'userId': jellyfin.userId,
    'includeItemTypes': 'Audio',
    'recursive': true,
    'limit': 0,
  },
);
final total = response.data?['TotalRecordCount'];
```

`request()` returns a `JellyfinResponse<T>` with `data`, `statusCode`,
`headers` and `uri`. It takes `method` (`'POST'`, `'DELETE'`),
`extraHeaders`, `data`, `absoluteUrl` and `cancelToken`; a `List` in
`queryParameters` repeats the key once for each value. An `extraHeaders`
entry replaces the header of the same name, whatever its case, and an
empty value removes it: `{'Authorization': ''}` sends no `Authorization`
header. `responseType` picks the decoding: `JellyfinResponseType.json`
(the default: JSON when the server says so, text otherwise), `plain`
(UTF-8 text) or `bytes` (a `Uint8List`). `get()`, `post()` and `delete()` are shorthands.

```dart
final m3u8 = await jellyfin.request<String>(
  '/Audio/${track.id}/main.m3u8',
  responseType: JellyfinResponseType.plain,
);
print(m3u8.data);
```

## Raw bytes

```dart
final response = await jellyfin.requestBytes(
  '/Items/${item.id}/Download',
  absoluteUrl: false,
);
final bytes = response.data;
```

`requestBytes()` holds the whole body in memory, which suits artwork and
small files. Its `url` is absolute by default, for a URL a builder made;
with `absoluteUrl: false` it is a path on the server. The session token
goes in the `Authorization` header to the connected server only (its
host and port): a full URL to any other host is requested without it,
unless `extraHeaders` names an `Authorization` of its own. For media, stream
the body (see Streamed body below) or write it to disk with `downloadToFile()`, in the [Events and downloads](https://pub.dev/documentation/dart_jellyfin/latest/topics/Events%20and%20downloads-topic.html) topic.

## Streamed body

```dart
final (url, _) = jellyfin.audio.directStreamUrl(itemId: track.id);
final res = await jellyfin.requestStream(url);
print('${res.contentLength} bytes, ${res.contentType}');
await for (final chunk in res.stream) {
  sink.add(chunk);
}
```

`requestStream()` returns a `JellyfinStreamedResponse` as soon as the
headers arrive. Listen to `stream` once; cancelling the subscription
closes the connection. A pause in the body longer than `receiveTimeout`
fails the stream, unless you pass `stallTimeout: false`.

## The `raw` map

Every model has a `raw` field for what the server sent beyond its typed
fields. It is `null` unless you ask for it:

```dart
JellyfinClient.keepRaw = true;
final item = await jellyfin.items.byId(itemId: itemId);
print(item?.raw?['ExternalUrls']);
```

`keepRaw` holds for every client on the isolate, and for the background
isolate a large answer is parsed on; set it before the request whose
models you want the map on, and change it between requests, not while
one is in flight. It is off by default because the map is the whole
decoded body: a page of `JellyfinItem` that keeps it holds about
thirteen times the memory of the typed fields alone. Events keep their
`raw` frame either way, and so do `JellyfinServerConfiguration`,
`JellyfinRemoteSearchResult`, `JellyfinUser` and `JellyfinSeriesTimer`,
whose map you edit or pick and send back. `items.updateMetadata()`
replaces the whole item: read it with `keepRaw` on and send its `raw`
with your changes.
