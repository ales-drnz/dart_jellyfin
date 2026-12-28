// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// The options of the libraries the integration suite creates.
///
/// A seeded library reads only what lies on disk. With the default
/// options the server asks MusicBrainz and TheAudioDb about "Test Artist"
/// and "Test Album", matches a real release, and takes its cover and an
/// extra artist from it. The suite then passed only while those services
/// answered: twice on CI MusicBrainz said `503 busy`, the album came back
/// without a cover, and the tests that read it failed.
///
/// An empty fetcher list turns every fetcher of that type off; a type
/// left out keeps the server's defaults. The cover is the `folder.jpg`
/// the bootstrap writes next to the tracks.
library;

const List<String> _types = [
  'MusicArtist',
  'MusicAlbum',
  'Audio',
  'Movie',
  'Series',
  'Season',
  'Episode',
];

/// `LibraryOptions` for `libraryStructure.add()`: local files only.
final Map<String, Object?> offlineLibraryOptions = Map.unmodifiable({
  'EnableInternetProviders': false,
  'TypeOptions': [
    for (final type in _types)
      {
        'Type': type,
        'MetadataFetchers': <String>[],
        'MetadataFetcherOrder': <String>[],
        'ImageFetchers': <String>[],
        'ImageFetcherOrder': <String>[],
      },
  ],
});
