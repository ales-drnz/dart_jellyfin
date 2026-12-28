This page shows how to list the playlists of a user, change what is in them and share them. A playlist belongs to the user who is signed in when you create it.

## Listing the playlists

A playlist is an item like an album or a track, so you list them with `items.list()`:

```dart
final playlists = await jellyfin.items.list(
  includeItemTypes: const [JellyfinItemKind.playlist],
  sortBy: const [JellyfinSortField.sortName],
  fields: JellyfinItemsApi.browseFields,
);
```

Then read the entries of the one that the user opens:

```dart
final entries = await jellyfin.playlists.items(
  playlistId: playlist.id,
  fields: JellyfinItemsApi.musicFields,
);

for (final track in entries.items) {
  print('${track.name} by ${track.albumArtist}');
}
```

`musicFields` adds the format and the bitrate of each track. Leave it out if you do not show them.

### Reading a long playlist

`playlists.items()` has `startIndex` and `limit`, but on a long playlist a page costs the server nearly as much as the whole. Ask for the ids of the entries instead, which is quick, and then for the tracks that the screen shows:

```dart
final info = await jellyfin.playlists.info(playlistId: playlist.id);
final trackIds = info?.itemIds ?? const <String>[];

Future<List<JellyfinItem>> readTracks(int from) => jellyfin.items.byIds(
  itemIds: trackIds.skip(from).take(100).toList(),
  fields: JellyfinItemsApi.browseFields,
);
```

With 5,000 tracks, the first 100 took 0.7 seconds this way and more than 5 with `playlists.items()`. The whole playlist took 3.5 seconds and 11.

The order is that of the playlist. A track that the user may not see is left out, so a page can be shorter than 100: count with `trackIds`. These tracks have no `playlistItemId`. To remove or move one, pass `JellyfinPlaylistEntryId(track.id)`, because on Jellyfin 12 the two ids are the same.

## Creating a playlist

```dart
final playlist = await jellyfin.playlists.create(
  name: 'Night drive',
  itemIds: [firstTrack.id, secondTrack.id],
);
```

A new playlist is private and holds audio. Pass `isPublic: true` to let everyone on the server open it, or `mediaType: 'Video'` for films.

## Changing the entries

Adding takes the ids of the tracks, and puts them at the end, or at the `position` you choose:

```dart
await jellyfin.playlists.addItems(
  playlistId: playlist.id,
  itemIds: [track.id],
);
```

Removing and moving take the id of the entry instead, which you find in `playlistItemId`. Only items that come from `playlists.items()` carry it:

```dart
final entryId = entries.items[oldIndex].playlistItemId;
if (entryId == null) return;

await jellyfin.playlists.moveItem(
  playlistId: playlist.id,
  playlistItemId: entryId,
  newIndex: 0,
);

await jellyfin.playlists.removeItems(
  playlistId: playlist.id,
  entryIds: [entryId],
);
```

The entry id has a type of its own, `JellyfinPlaylistEntryId`, so the analyzer stops you if you pass the id of a track by mistake.

### More than 100 tracks

`addItems` and `removeItems` take any number of ids and send them in groups of 100, one after the other. If a group fails, the call throws and the groups before it stay done: read the playlist again before you try once more, or some tracks end up in it twice. `create` and `update` send the whole list in one request, so they have no such halfway state.

### When a track is in the playlist twice

The server gives both copies the same entry id, so it cannot tell them apart. You may want to warn the user before removing one of them.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/entries.svg" width="100%" alt="Three states of a playlist. It starts as A, B, A, C; moveItem(A, 3) moves the first copy of A, giving B, A, C, A; removeItems with the id of A then removes both copies and leaves B and C, because both copies have the same playlistItemId"></picture>

If your app lets the user edit the whole playlist, send the finished list instead. `update` replaces every entry with the ids you pass:

```dart
await jellyfin.playlists.update(
  playlistId: playlist.id,
  ids: [for (final track in edited) track.id],
);
```

## Renaming and deleting

```dart
await jellyfin.playlists.rename(playlistId: playlist.id, name: 'Late night');
await jellyfin.playlists.delete(playlistId: playlist.id);
```

These calls can take up to a second longer when they follow a change to the entries. The server saves such a change shortly after it has answered, and a new name that arrives in the meantime is lost. The package waits for you, so there is nothing to add in your app.

<picture><img src="https://raw.githubusercontent.com/ales-drnz/dart_jellyfin/main/imgs/figures/settle.svg" width="100%" alt="On an axis of 1.2 s, renameSettle holds rename() until 1 s after the last entry write. Red points mark renames sent at once, which were lost; bars show when none was lost any more: from 0.5 s on with 12.2 and from 0.1 s on with 12.4"></picture>

It only knows about changes made through the same `JellyfinClient`. A change from another app can still get in the way.

## Sharing

To open a playlist to everyone, or make it private again:

```dart
await jellyfin.playlists.update(playlistId: playlist.id, isPublic: true);
```

`create` and `update` take a list of `users` to share it with. In `update` that list takes the place of the one before. You can also share it with one person, and decide whether they may change it:

```dart
await jellyfin.playlists.setUserAccess(
  playlistId: playlist.id,
  userId: friend.id,
  canEdit: true,
);

await jellyfin.playlists.removeUserAccess(
  playlistId: playlist.id,
  userId: friend.id,
);
```

For a screen that shows how things stand, `info` tells whether the playlist is public and who it is shared with:

```dart
final info = await jellyfin.playlists.info(playlistId: playlist.id);
if (info != null) {
  print(info.isPublic ? 'Public' : 'Private');
  for (final share in info.shares) {
    print('${share.userId} ${share.canEdit ? 'can edit' : 'can listen'}');
  }
}
```
