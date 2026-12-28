The package runs in a browser, compiled to JavaScript or to WebAssembly, and is tested there in Chrome. The calls are the same as everywhere else. What changes is that the browser stands between your app and the server, with rules of its own. This page says where you notice them.

## When the server looks dead but is not

A web page may read an answer from another address only if the server there allows it. The rule is called CORS. Jellyfin 12.4 allows it, but a proxy in front of the server may not.

When permission is missing, the browser does not say so to your app. The call fails with type `connection` and `isTransient` is true, exactly as if the server were off, and a retry policy sends the request again for nothing. If an address works in your app on a phone and not on the web, open the console of the browser. The reason is written there.

### An https page and an http server

A page that was loaded over `https` cannot normally call a server over `http`. This is a rule of browsers, and the error is again the one of a server that is off. Many home servers have only an `http` address, so either give the server a certificate or serve your page over `http` too.

Chrome makes an exception for the local network from version 142. A page on the internet that calls an address such as `http://192.168.1.20` or `http://server.local` makes Chrome ask the user for permission. If the user agrees, the call goes through. If not, it fails like all the others. A name such as `music.example.com` stays blocked, even when it leads to a machine at home. Do not count on this in other browsers.

## What the errors leave out

The browser hides part of what a server says, so three things that you may rely on elsewhere are missing:

- `e.retryAfter` is `null` when the server is on another address, even if it said how long to wait. Have a value of your own ready: `e.retryAfter ?? const Duration(seconds: 5)`.
- `e.isCertificateError` is always false. A refused certificate looks like a server that is off.
- A token refused by the WebSocket of `notifications` gives a `connection` error and not an `auth` one. To know whether the user has to sign in again, call `jellyfin.user.currentUser()`, as the loop in [Events and downloads](https://pub.dev/documentation/dart_jellyfin/latest/topics/Events%20and%20downloads-topic.html) does.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/browser.svg" width="100%" alt="Five failures. Elsewhere a server that is off gives connection, a refused certificate adds isCertificateError, a refused socket token gives auth, and the rules on CORS and on http from an https page do not exist. In a browser all five are a JellyfinException of type connection."></picture>

## Redirects

The browser follows redirects by itself, before the package can look at them. The token stays behind when a redirect leads to another host, so the call then fails as if nobody were signed in. Connect to the final address instead, as [System](https://pub.dev/documentation/dart_jellyfin/latest/topics/System-topic.html) shows.

The `finalUri` of a response still tells you which address answered. Some characters in it can be written in another way, such as `%27` for an apostrophe, so compare the host and not the whole text.

## Saving a file

`downloadToFile` is not there, because a page has no disk to write to. To let the user save a track, give its address to the browser, which downloads it on its own:

```dart
final url = jellyfin.items.downloadUrl(itemId: track.id);
await launchUrl(Uri.parse(url));
```

`launchUrl` comes from the `url_launcher` package. The address contains the token, so do not show it on the page.

When your app needs the data itself, `requestBytes` holds a small file in memory and `requestStream` hands over a large one as it arrives. Both are in [Raw requests](https://pub.dev/documentation/dart_jellyfin/latest/topics/Raw%20requests-topic.html). The `contentLength` of a stream is the size on the network. If the server compressed the answer, more bytes than that arrive, so keep a progress bar from passing the end:

```dart
final response = await jellyfin.requestStream(url);
final total = response.contentLength;
var received = 0;

await for (final chunk in response.stream) {
  received += chunk.length;
  if (total != null) showProgress(min(1, received / total));
}
```

## Large answers

Elsewhere the package reads large answers on a background isolate. Browsers have none, so the work happens in place and the interface waits for it. While something is on the screen, ask for pages of about 100 entries.
