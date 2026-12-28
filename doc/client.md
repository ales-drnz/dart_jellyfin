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

Keep it out of the backups of the phone. Restored on a second phone, it would be the same on both, and a sign-in on one would sign the other out.

If you do not know the server's address yet, leave out `baseUrl` and call `jellyfin.connect(url)` once the user has typed it. The address must start with `http://` or `https://`, so add it if the user left it out.

### The local network on a phone

A server at home is on the local network, and phones ask the user before an app may reach it.

On iOS, say why your app needs it. The text appears when the system asks. Add it to `Info.plist`:

```xml
<key>NSLocalNetworkUsageDescription</key>
<string>To play the music on your Jellyfin server</string>
```

On Android, an app that targets SDK 37 or later declares this permission in the manifest, and requests it before it connects:

```xml
<uses-permission android:name="android.permission.ACCESS_LOCAL_NETWORK" />
```

Without the permission the server seems not to answer, and calls usually end with a `timeout`. An app that targets an earlier SDK needs only `INTERNET`.

## Signing in with a password

```dart
try {
  final auth = await jellyfin.user.authenticateByName(
    username: username,
    password: password,
  );
  jellyfin.setSession(token: auth.accessToken, userId: auth.user.id);
} on JellyfinException catch (e) {
  if (e.isSessionRefused) {
    showError('Wrong user name or password');
  } else if (e.isForbidden) {
    showError('The server does not let this user in');
  } else if (e.isNetworkFailure) {
    showError('The server does not answer');
  } else {
    showError('Signing in failed. Check the address of the server');
  }
}
```

The second case is a user whose account is disabled, or who may sign in only at certain hours or only at home. The password can be right, so do not ask for it again.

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
  if (e.isSessionRefused) {
    showSignIn();
  } else if (e.isForbidden) {
    showError('The server does not let you in now'); // the token is good
  } else {
    showOffline(); // the server did not answer, the token may still be good
  }
}
```

### Opening the first screen faster

The first screen of an app often asks for several things at once, and each opens a connection of its own. If you have a moment before it, for example while the app starts, open them early:

```dart
await Future.wait([
  for (var i = 0; i < 3; i++)
    jellyfin.request<Object?>('/System/Ping', coalesce: false),
]);
```

With a delay of 100 ms between the app and the server, a screen that asks for three things then took 220 ms instead of 430. Without `coalesce: false`, equal requests are sent once and open one connection. By default a connection that nobody uses closes after 15 seconds.

### Signing out and changing server

```dart
await jellyfin.sessions.reportSessionEnded();
jellyfin.clearSession();
```

The first call tells the server, which then stops accepting the token. The second makes the client forget the user. Delete the token you stored, too.

To move to another server, call `clearSession()` and then `connect(url)`. `connect` alone keeps the token, which a different server would not recognise.

### Changing user while calls are running

The answer to a call can arrive after the change, and still belongs to the user who made it. A call that fails is not sent again as the new user. Give the calls of each user a token to cancel, so that nothing of the old one reaches the screen:

```dart
var userToken = JellyfinCancelToken();

void changeUser({required String token, required String userId}) {
  userToken.cancel(); // drop what the previous user asked for
  userToken = JellyfinCancelToken();
  jellyfin.setSession(token: token, userId: userId);
}

final albums = await jellyfin.withCancelToken(userToken).items.latest();
```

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

Many servers at home have only an `http` address, and these native clients follow the rules of the system, which can refuse it. The call then fails as if the server were off. Allow such addresses in your app: on Android with `cleartextTrafficPermitted` in the network security configuration, on iOS and macOS with `NSAllowsLocalNetworking` under `NSAppTransportSecurity` in `Info.plist`.

[Raw requests](https://pub.dev/documentation/dart_jellyfin/latest/topics/Raw%20requests-topic.html) shows how to trust a certificate of your own and how to test your app without a server.

```dart
final jellyfin = JellyfinClient(
  baseUrl: 'https://jellyfin.example.com',
  credentials: credentials,
  httpClient: myHttpClient,
);
```

## Closing the client

```dart
jellyfin.close();
```

Call it when you no longer need the server. If you passed your own `httpClient`, close that one yourself.
