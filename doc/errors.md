When something goes wrong, every call throws a `JellyfinException`. This page shows how to tell the cases apart, how to have failed requests sent again, and how to cancel the ones you no longer need. The last section is about reading long lists page by page.

## Handling an error

By default a call that fails is not repeated, and the client never signs in again by itself. It throws, and your app decides:

```dart
try {
  final albums = await jellyfin.items.list(parentId: musicLibraryId);
  showAlbums(albums.items);
} on JellyfinException catch (e) {
  if (e.isCancelled) return; // your app cancelled it
  if (e.isNetworkFailure) {
    showError('The server does not answer');
  } else if (e.isSessionRefused) {
    showSignIn(); // the token is no longer valid
  } else if (e.isForbidden) {
    showError('This user is not allowed to do that');
  } else {
    showError('Something went wrong');
    log(e.toString());
  }
}
```

`isSessionRefused` is a 401: the user has to sign in again, with a password or Quick Connect. `isForbidden` is a 403: the server knows the user and says no, so signing in again would not help. `isAuthError` is true for both.

`message` is written for developers, so put your own words on the screen.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/errors.svg" width="100%" alt="A table of the ten values of JellyfinErrorType with what happened. isNetworkFailure covers connection and timeout; isTransient covers those two, serverError and, among badRequest, only 429; isAuthError covers auth, 401 or 403. The other five answer no"></picture>

`isTransient` is true for the errors that may go away by themselves. Use it to decide whether to show a "try again" button.

### When the certificate is refused

A server with a certificate that is self-signed, expired or made for another name gives a network failure, like a server that is off. `isCertificateError` tells the two apart:

```dart
try {
  await jellyfin.items.list();
} on JellyfinException catch (e) {
  if (e.isCertificateError) {
    showError('The certificate of this server is not trusted');
  } else if (e.isNetworkFailure) {
    showError('The server does not answer');
  }
}
```

`isTransient` is true here as well, because the sign-in page of a public Wi-Fi causes the same error and goes away. So in a loop that keeps trying, look at `isCertificateError` first. The error is recognised with the default client. With an HTTP client of your own it can be `false`, and in a browser it always is. [Raw requests](https://pub.dev/documentation/dart_jellyfin/latest/topics/Raw%20requests-topic.html) shows how to accept a certificate of your own.

### When something does not exist

A method that looks up one thing returns `null` when the server does not have it, so you do not need to catch anything:

```dart
final album = await jellyfin.items.byId(itemId: albumId);
if (album == null) showError('This album is no longer on the server');
```

Everywhere else a missing item is an exception with `isNotFound`.

### Writing errors to a log

`e.toString()` is safe to log. Stream addresses contain the user's token, and it is replaced there with `REDACTED`. The `body` and the `cause` of the exception are left as they came, so keep them out of logs that you share.

A wrong argument, such as a page size of zero, throws an `ArgumentError` instead. It is a mistake in the code and not something to catch.

## Retrying

On a phone that moves between networks, many failures last less than a second. The client can send those requests again for you:

```dart
final jellyfin = JellyfinClient(
  baseUrl: 'https://jellyfin.example.com',
  credentials: credentials,
  retryPolicy: const JellyfinRetryPolicy(),
);
```

With these values a request is sent up to three times. The waits in between are short and random, so that many clients do not come back to a busy server together. If the server says how long to wait, the client follows it, up to `maxDelay`.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/retry.svg" width="100%" alt="Attempts on a time axis: the longest waits are 0.3 and 0.6 s, an example has 0.21 and 0.38 s, and a Retry-After of 1 waits 1 s. Bars show the longest wait after attempts 1 to 6: 0.3, 0.6, 1.2, 2.4, 4.8 and 5 s. Only GET and HEAD are sent again"></picture>

Only calls that read are repeated. When a call that changes something fails, the server may already have done it, and a second attempt could do it twice. An error 500 is not repeated either, because it usually comes back the same. Three more requests are sent only once: a `GET` with `coalesce: false`, which may change something, one that was asked for before another user signed in, and one that failed on the certificate of the server.

To be more patient, change the numbers:

```dart
const patient = JellyfinRetryPolicy(
  maxAttempts: 5,
  initialDelay: Duration(milliseconds: 500),
  maxDelay: Duration(seconds: 10),
);
```

When the server is off, the user then waits longer to see the error.

## Cancelling

When the user leaves a page or types another letter, the answer on its way is no longer wanted. Give the requests of that page a token, and cancel it:

```dart
JellyfinCancelToken? pageToken;

Future<void> openLibrary(String libraryId) async {
  pageToken?.cancel(); // drop what the previous page asked for
  final token = pageToken = JellyfinCancelToken();

  try {
    final albums = await jellyfin.withCancelToken(token).items.list(
          parentId: libraryId,
          includeItemTypes: const [JellyfinItemKind.musicAlbum],
          limit: 50,
        );
    showAlbums(albums.items);
  } on JellyfinException catch (e) {
    if (!e.isCancelled) showError('The albums cannot be read');
  }
}
```

`withCancelToken` returns the same client with the token attached. It keeps the connection and the user, and costs nothing, so make one for each page. A token works once: after `cancel`, every call that uses it fails, and the next page needs a new one.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/cancel.svg" width="100%" alt="A time line with token.cancel() as a black line. The call in flight ends there with type cancelled, a call made later fails at once, a GET that two callers share goes on for the other one, and the event socket stays open. All calls go through withCancelToken"></picture>

When two parts of your app ask for the same thing at the same time, the client sends one request and gives both the answer. Cancelling one of them does not disturb the other. To send every request on its own, create the client with `coalesceGets: false`.

## Reading a long list

A library can have tens of thousands of tracks. `JellyfinPaging` asks for them a page at a time and gives you one stream:

```dart
final tracks = JellyfinPaging.items(
  (start, size) async {
    final page = await jellyfin.items.list(
      parentId: musicLibraryId,
      includeItemTypes: const [JellyfinItemKind.audio],
      sortBy: const [JellyfinSortField.sortName],
      startIndex: start,
      limit: size,
      enableTotalRecordCount: false,
    );
    return page.items;
  },
  pageSize: 500,
  prefetch: true,
);

await for (final track in tracks) {
  await database.save(track);
}
```

Your function reads one page, from `start`. Give it a fixed order with `sortBy`, so that no track is missed or repeated between two pages. `JellyfinSortField.random` is not one: the server shuffles again for each page. A search with `searchTerm` cannot be read this way either, because [the server stops after three pages](https://pub.dev/documentation/dart_jellyfin/latest/topics/Search%20and%20lyrics-topic.html). The total is not needed here, and leaving it out saves the server the work of counting.

The default page has 100 rows. To read a whole list, ask for 500: each page costs a trip to the server and back. On a connection with a delay of 100 ms, 3,000 tracks took about 6 seconds in pages of 100 and about 2 in pages of 500.

With `prefetch: true` the next page is already on its way while you work on this one. It saves time only if your loop does some work between two pages, such as writing to a database. A loop that only collects the rows gains nothing from it.

With `atOnce: 2` or `atOnce: 3`, that many pages travel together, which helps such a loop too. On a server on the same machine, 15,000 tracks took about 10 seconds one page at a time, 6 with 2 and 5 with 3. The server works harder for it: with 3 it used half as much processor time again. More pages at once are not allowed, because they gain nothing: with 6 the same list took 6 seconds.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/paging.svg" width="100%" alt="JellyfinPaging.items reads 250 example rows in pages of 100, 100 and 50, and the short page ends it. With 120 ms a request and 80 ms of work, three pages take 600 ms one after the other and 440 ms with prefetch, where the next request leaves early"></picture>

If a page fails, the stream ends with its `JellyfinException`. Leaving the loop with `break` stops the reading. Use `limit` to stop after a number of rows, and `JellyfinPaging.pages` to get whole pages, for example to save each one in a single transaction.
