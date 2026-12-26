The package has a method for nearly everything the server can do. When it does not have the one you need, you can call the server yourself. You keep the URL of the server, the token, the retries and the exceptions of the client, so you only write the part that is different. At the end you find how to trust a certificate of your own and how to test your app without a server.

## Calling any endpoint

Suppose you want the channels that broadcast sport. The server can filter them, but `liveTv.channels()` has no parameter for it:

```dart
final response = await jellyfin.request<Map<String, Object?>>(
  '/LiveTv/Channels',
  queryParameters: {'userId': jellyfin.userId, 'isSports': true},
);

final rows = response.data?['Items'] as List<Object?>? ?? const [];
final channels = [
  for (final row in rows) JellyfinItem.fromJson(row! as Map<String, Object?>),
];
```

The path starts from the URL of your server. `response.data` is the answer as Dart maps and lists, and the type between the angle brackets says which of them you expect. If the server sends something else, the call throws. The models have a `fromJson`, so you can turn the answer into the classes you already use.

The same works for a plugin that adds endpoints of its own to the server. The [documentation of the Jellyfin API](https://api.jellyfin.org) lists the standard ones with their parameters.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/raw.svg" width="100%" alt="request sends any method to a path and decodes the body, requestBytes gets a full URL into memory, requestStream hands the body over as it arrives. A table of options follows: coalesce: false, extraHeaders and JellyfinClient.keepRaw, false by default"></picture>

### Sending data

```dart
await jellyfin.post<void>(
  '/MyPlugin/Settings',
  data: {'Enabled': true},
);
```

Maps and lists are sent as JSON. `get`, `post` and `delete` are short forms of `request`, which also takes a `method` for anything else.

As with every other call, only `GET` requests are repeated by a retry policy. Errors are the usual `JellyfinException`, described in [Errors and paging](https://pub.dev/documentation/dart_jellyfin/latest/topics/Errors%20and%20paging-topic.html).

### Answers that are not JSON

An answer that is not JSON arrives as text. If you want the text even when the server calls it JSON, say so:

```dart
final response = await jellyfin.request<String>(
  '/MyPlugin/Report',
  responseType: JellyfinResponseType.plain,
);
```

### Requests that must not be shared

When two identical `GET` requests are made at the same time, the client sends only one. That is wrong for the rare endpoint that changes something on the server, or gives an answer that is good only once. For those, add `coalesce: false`, which also keeps a retry policy from repeating them:

```dart
final response = await jellyfin.request<Map<String, Object?>>(
  '/MyPlugin/OneTimeCode',
  coalesce: false,
);
```

### Changing the headers

`extraHeaders` adds a header, or replaces the one with the same name. An empty value removes it: with `{'Authorization': ''}` the request goes out without saying who you are.

## Getting a small file

```dart
final response = await jellyfin.requestBytes(imageUrl);
final bytes = response.data;
```

`requestBytes` holds the whole file in memory, which is fine for an image. It expects a full URL, like those the package builds. For a path on your server, add `absoluteUrl: false`.

The token is sent only to your own server. A URL on any other host is requested without it, so you can load artwork from another site safely.

## Reading a large file as it arrives

```dart
final (url, _) = jellyfin.audio.directStreamUrl(itemId: track.id);
final response = await jellyfin.requestStream(url);

print('${response.contentLength} bytes of ${response.contentType}');
await for (final chunk in response.stream) {
  analyser.add(chunk);
}
```

Use this when you want to process the data on the way. To save it to disk, `downloadToFile` does more for you, and [Events and downloads](https://pub.dev/documentation/dart_jellyfin/latest/topics/Events%20and%20downloads-topic.html) explains it.

Always listen to `stream`, even if you then stop early, because the connection stays open until you do. If the data stops for longer than the `receiveTimeout` of the client, the stream fails. Pass `stallTimeout: false` for a source that can be silent for minutes.

## Reading a field the package does not have

The models have fields for what most apps use. The server often sends more, and you can keep all of it:

```dart
JellyfinClient.keepRaw = true;

final album = await jellyfin.items.byId(itemId: albumId);
final links = album?.raw?['ExternalUrls'];
```

Every model has a `raw` map, which is `null` unless you turn this on. The names in it are the server's own.

It is off by default because of memory: an item with its `raw` takes more than four times as much. It applies to every client in your app. If you need it in one place only, you can turn it on before that request and off after the answer.

### Editing what the server sent

Some calls replace a whole object on the server, and clear what you leave out. Start from `raw`, so that nothing gets lost:

```dart
JellyfinClient.keepRaw = true;

final item = await jellyfin.items.byId(itemId: itemId);
if (item != null) {
  await jellyfin.items.updateMetadata(
    itemId: item.id,
    body: {...item.raw!, 'Overview': newOverview},
  );
}
```

A few models exist to be edited and sent back, and always have their `raw`: `JellyfinUser`, `JellyfinServerConfiguration`, `JellyfinSeriesTimer` and `JellyfinRemoteSearchResult`. The events have it as well.

## Trusting a certificate of your own

A server with a certificate that you signed yourself is refused by default, and the exception answers true to `isCertificateError`. Tell the client which certificate to trust. The WebSocket of `notifications` does not go through `httpClient`, so it needs the same certificate in `webSocketConnector`:

```dart
import 'dart:io';
import 'package:http/io_client.dart';
import 'package:web_socket_channel/io.dart';

final context = SecurityContext(withTrustedRoots: true)
  ..setTrustedCertificatesBytes(certificate);

final jellyfin = JellyfinClient(
  baseUrl: 'https://jellyfin.example.com',
  credentials: credentials,
  httpClient: IOClient(HttpClient(context: context)),
  webSocketConnector: (uri, connectTimeout) => IOWebSocketChannel.connect(
    uri,
    customClient: HttpClient(context: context),
    connectTimeout: connectTimeout,
  ),
);
```

`certificate` holds the bytes of a PEM file that comes with your app or that the user has chosen. The same two parameters serve for a client certificate or a proxy. The address passed to `webSocketConnector` contains the token, so do not log it.

## Testing your app

Your code can be tested without a server. `MockClient`, from `package:http`, answers in its place:

```dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  test('lists the albums', () async {
    final jellyfin = JellyfinClient(
      baseUrl: 'http://server.test',
      credentials: credentials,
      httpClient: MockClient((request) async {
        if (request.url.path != '/Items') return http.Response('', 404);
        return http.Response(
          jsonEncode({
            'Items': [
              {'Id': 'a1', 'Name': 'First album', 'Type': 'MusicAlbum'},
            ],
            'TotalRecordCount': 1,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    jellyfin.setSession(token: 'token', userId: 'user');

    final page = await jellyfin.items.list();
    expect(page.items.single.name, 'First album');
  });
}
```

Write the JSON as the server does. To see what your app does when the server is off, throw `http.ClientException('offline')` in the function.

A `MockClient` accepts any header, even one that a real connection refuses, so try the headers you add yourself against a real server once. The WebSocket does not go through it.
