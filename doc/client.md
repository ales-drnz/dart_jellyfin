`JellyfinClient` is your app's connection to one Jellyfin server. This page takes you from creating it to a signed-in user, and shows how to keep that user signed in the next time the app starts. You need a server with Jellyfin 12.0 or later.

## Creating the client

```dart
final jellyfin = JellyfinClient(
  baseUrl: 'https://jellyfin.example.com',
  credentials: JellyfinCredentials(
    client: 'MyApp',
    device: 'iPhone',
    deviceId: deviceId,
    version: '1.0.0',
  ),
);
```

The credentials describe your app, not the user. The server shows the names in its list of devices, so choose something the user will recognise.

`deviceId` is how the server tells one installation from another. Create a UUID the first time the app runs, save it, and use the same one from then on. If it changes at every start, the server sees a new device each time.

If you do not know the server's address yet, leave out `baseUrl` and call `jellyfin.connect(url)` once the user has typed it. The address must start with `http://` or `https://`, so add it if the user left it out.

## Signing in with a password

```dart
try {
  final auth = await jellyfin.user.authenticateByName(
    username: username,
    password: password,
  );
  jellyfin.setSession(token: auth.accessToken, userId: auth.user.id);
} on JellyfinException catch (e) {
  showError(e.isAuthError ? 'Wrong user name or password' : e.message);
}
```

Signing in gives you a token. `setSession` tells the client to use it, and from then on every call acts for that user.

You can also let the user pick their name instead of typing it. `jellyfin.user.publicUsers()` returns the users that the server shows on its own sign-in page, and it works before anyone has signed in.

## Signing in with Quick Connect

Typing a password on a TV is tedious. With Quick Connect the new device shows a short code, and the user approves it on a phone or computer where they are already signed in.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/quick.svg" width="100%" alt="On a time axis in seconds, the new device calls initiate and shows 482913, then asks state every 2 s. After a signed in device calls authorize, state answers true, authenticateWithQuickConnect gives the token and setSession keeps it"></picture>

```dart
if (!await jellyfin.quickConnect.enabled()) return; // the server has it turned off

final request = await jellyfin.quickConnect.initiate();
showCode(request.code);

while (!(await jellyfin.quickConnect.state(secret: request.secret)).authenticated) {
  await Future<void>.delayed(const Duration(seconds: 2));
}

final auth = await jellyfin.user.authenticateWithQuickConnect(
  secret: request.secret,
);
jellyfin.setSession(token: auth.accessToken, userId: auth.user.id);
```

The loop asks the server every two seconds whether the code has been approved. In a real app, stop it when the user leaves the screen. A code does not last forever: if `state` throws, offer the user a new one.

Your app can be on the other side too. When the user is signed in and types a code from another device, approve it with:

```dart
await jellyfin.quickConnect.authorize(code: code);
```

## Staying signed in

The client does not save anything. Store the token and the user id after signing in, somewhere safe such as the Keychain or the Android Keystore, and give them back at the next start:

```dart
jellyfin.setSession(token: savedToken, userId: savedUserId);
```

The user may have been removed in the meantime, or the token revoked. A quick way to find out is to ask who you are:

```dart
try {
  final me = await jellyfin.user.currentUser();
  showHome(me.name);
} on JellyfinException catch (e) {
  if (e.isAuthError) {
    showSignIn();
  } else {
    showOffline(); // the server did not answer, the token may still be good
  }
}
```

### Signing out and changing server

```dart
await jellyfin.sessions.reportSessionEnded();
jellyfin.clearSession();
```

The first call tells the server, which then stops accepting the token. The second makes the client forget the user. Delete the token you stored, too.

To move to another server, call `clearSession()` and then `connect(url)`. `connect` alone keeps the token, which a different server would not recognise.

### Changing user while calls are running

A call that is already on its way belongs to the user who started it, and its answer can arrive after the change. If it fails, the client does not send it again as the new user, not even with a retry policy: you get the error. Give the calls of each user a token to cancel, so that nothing of the old one reaches the screen:

```dart
var userToken = JellyfinCancelToken();

void changeUser({required String token, required String userId}) {
  userToken.cancel(); // drop what the previous user asked for
  userToken = JellyfinCancelToken();
  jellyfin.setSession(token: token, userId: userId);
}

final albums = await jellyfin.withCancelToken(userToken).items.latest();
```

[Errors and paging](https://pub.dev/documentation/dart_jellyfin/latest/topics/Errors%20and%20paging-topic.html) says more about cancelling.

## Letting a player use the token

Audio and video players make their own requests, so the token has to travel with them. The stream URLs that this package builds already contain it, so most apps have nothing to do here. If you build a request yourself, send this header:

```dart
final header = JellyfinAuthHeader.build(
  credentials,
  token: jellyfin.token,
);

final headers = {'Authorization': header};
```

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/header.svg" width="100%" alt="The Authorization header, MediaBrowser, with Client, Device, DeviceId, Version and Token, and where each value comes from. Your server, same host and port as baseUrl, gets all five fields; any other host gets the header without Token"></picture>

## Timeouts, retries and other options

The client allows 15 seconds to connect and 30 for the reply. Once data is arriving, it gives up only if nothing comes for 30 seconds, so a large download is not cut off for being slow.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/time.svg" width="100%" alt="Two charts on one axis of 60 s. The headers have connectTimeout, 15 s, plus receiveTimeout, 30 s: a timeout at 45 s. In the body the seconds since the last chunk start again at each chunk, and at 30 s of silence the call times out"></picture>

You can change these when you create the client. The other options worth knowing are:

| Option | Default | Change it when |
| :--- | :--- | :--- |
| `connectTimeout` | 15 s | You want to know sooner that a server is off |
| `receiveTimeout` | 30 s | Your server needs longer for heavy requests |
| `retryPolicy` | no retries | Your users are often on a poor connection |
| `maxConnectionsPerHost` | no limit | You load many covers at once. About 16 works well |

[Errors and paging](https://pub.dev/documentation/dart_jellyfin/latest/topics/Errors%20and%20paging-topic.html) explains how retries work. The [JellyfinClient](https://pub.dev/documentation/dart_jellyfin/latest/dart_jellyfin/JellyfinClient/JellyfinClient.html) reference has the complete list.

### Using your own HTTP client

The package sends its requests through `package:http`, so you can pass any client that works with it. On phones, the native ones from `cronet_http` and `cupertino_http` add HTTP/2 and follow the proxy settings of the system. The options that concern connections, `maxConnectionsPerHost` among them, then belong to your client.

```dart
final jellyfin = JellyfinClient(
  baseUrl: 'https://jellyfin.example.com',
  credentials: credentials,
  httpClient: myHttpClient,
);
```

### A certificate of your own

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

Your own code can be tested without a server. `MockClient`, from `package:http`, answers in its place:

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

The client reads the answer as if it came from the network, so write the JSON as the server does. To see what your app does when the server is off, throw `http.ClientException('offline')` in the function: the call then fails with `isNetworkFailure`.

A `MockClient` accepts whatever your app sends. A header with a character that a real connection refuses passes in the test, so try the headers you add yourself against a real server once. The WebSocket does not go through it either.

## Closing the client

```dart
jellyfin.close();
```

Call it when you no longer need the server. If you passed your own `httpClient`, close that one yourself.
