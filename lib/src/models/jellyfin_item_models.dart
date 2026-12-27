// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../api/jellyfin_images_api.dart';
/// @docImport '../jellyfin_client.dart';
library;

import 'dart:collection';

import '../jellyfin_json.dart';
import '../jellyfin_vocabulary.dart';
import 'jellyfin_browse_models.dart';

// ---------------------------------------------------------------------------
// Items (BaseItemDto subset)
// ---------------------------------------------------------------------------

/// A playlist entry's id ([JellyfinItem.playlistItemId]): what
/// `playlists.removeItems` and `playlists.moveItem` take.
///
/// A type of its own so that an item id cannot be passed where an entry
/// id is meant. On Jellyfin 12.2 the two have the same value, but the API
/// keeps them apart and older servers did not. It is the wire string, so
/// it reads and compares as one; build one from a stored string with
/// `JellyfinPlaylistEntryId(id)`.
///
/// {@category Playlists}
extension type const JellyfinPlaylistEntryId(String value) implements String {}

/// Subset of `BaseItemDto`. Hand-rolled — the full DTO has 153 fields,
/// here we lift only what music apps use today. Anything else lives in
/// [JellyfinItem.raw] when [JellyfinClient.keepRaw] is on.
///
/// {@category Library}
final class JellyfinItem {
  /// Stable server-side item id.
  final String id;

  /// Display name.
  final String name;

  /// `BaseItemKind` string; see [JellyfinItemKind] for the recognised values.
  final String? type;

  /// `'Audio' | 'Video' | 'Photo' | 'Book' | 'Unknown'`.
  final String? mediaType;

  /// Library kind for collection-folder items; otherwise null.
  final String? collectionType;

  /// Server-computed sort key (often differs from [name] for "The …" handling).
  final String? sortName;

  /// Original-language title, when known.
  final String? originalTitle;

  /// Plot or description blurb.
  final String? overview;

  /// Parent folder/album/season id.
  final String? parentId;

  /// Id of the owning series, for episodes.
  final String? seriesId;

  /// Owning series name, for episodes.
  final String? seriesName;

  /// Id of the owning season, for episodes.
  final String? seasonId;

  /// Owning season name, for episodes.
  final String? seasonName;

  /// Id of the owning album, for tracks.
  final String? albumId;

  /// Album title, for tracks.
  final String? album;

  /// Primary album artist string, for tracks.
  final String? albumArtist;

  /// All album-artist names, for tracks with multiple credits.
  final List<String> albumArtists;

  /// All track-level artist names.
  final List<String> artists;

  /// Artist references with ids, when the server returns them.
  final List<JellyfinArtistRef> artistItems;

  /// Album artists with their ids (`AlbumArtists`), the id form of
  /// [albumArtists] — what a "go to artist" link needs.
  final List<JellyfinArtistRef> albumArtistItems;

  /// Genres with their ids (`GenreItems`, sent with the `Genres` field):
  /// the ids `items.list(genreIds:)` and `instantMix.fromItem` take, so a
  /// genre chip needs no lookup by name.
  final List<JellyfinNameGuidPair> genreItems;

  /// The entry id inside a playlist (`PlaylistItemId`), present only on
  /// items read from `playlists.items`; pass it to
  /// `playlists.removeItems(entryIds:)` / `playlists.moveItem`.
  ///
  /// On Jellyfin 12.2 it is the *item* id (verified): two copies of one
  /// track share it, removing it removes every copy, and moving it moves
  /// the first. The server offers no way to address one copy of a
  /// duplicate.
  final JellyfinPlaylistEntryId? playlistItemId;

  /// Track number / episode number / generic index within the parent.
  final int? indexNumber;

  /// Disc number / season number / generic parent index.
  final int? parentIndexNumber;

  /// Release year.
  final int? productionYear;

  /// Original release date, in UTC.
  final DateTime? premiereDate;

  /// When the item was first ingested by the server, in UTC.
  final DateTime? dateCreated;

  /// `RunTimeTicks`, where 1 ms = 10_000 ticks.
  final int? runTimeTicks;

  /// The container of the file, such as `'flac'`, or all the names of its
  /// family: an `.m4a` has `'mov,mp4,m4a,3gp,3g2,mj2'` (12.4). For one name,
  /// the extension of a download say, read [JellyfinMediaSource.container]
  /// from [mediaSources].
  final String? container;

  /// Available media sources (file variants the server can serve).
  final List<JellyfinMediaSource> mediaSources;

  /// Top-level media streams (audio/video/subtitle/lyrics).
  final List<JellyfinMediaStream> mediaStreams;

  /// `true` when this item is a folder (album, series, season, library, …).
  final bool isFolder;

  /// Child count for folder-like items.
  final int? childCount;

  /// Items below this one at any depth (`RecursiveItemCount`), sent when
  /// `fields` has `RecursiveItemCount`: an album's or an artist's tracks.
  /// 12.2 omitted it, rather than sending 0, for an artist with no tracks
  /// of its own.
  final int? recursiveItemCount;

  /// Albums (`AlbumCount`) — with [songCount] and the other counts below,
  /// sent on artists, genres and other grouping items when `fields` has
  /// `ItemCounts`. The server sends them flat on the item; there is no
  /// `ItemCounts` object in the answer (verified on 12.2).
  final int? albumCount;

  /// Tracks (`SongCount`); see [albumCount].
  final int? songCount;

  /// Artists (`ArtistCount`); see [albumCount].
  final int? artistCount;

  /// Music videos (`MusicVideoCount`); see [albumCount].
  final int? musicVideoCount;

  /// Movies (`MovieCount`); see [albumCount].
  final int? movieCount;

  /// Series (`SeriesCount`); see [albumCount].
  final int? seriesCount;

  /// Episodes (`EpisodeCount`); see [albumCount].
  final int? episodeCount;

  /// Trailers (`TrailerCount`); see [albumCount].
  final int? trailerCount;

  /// Live TV programs (`ProgramCount`); see [albumCount].
  final int? programCount;

  /// Credited people (`People`), sent when `fields` has `People`: cast
  /// and crew on video, and on music the artists, album artists and
  /// composers, each with its [JellyfinItemPerson.type].
  final List<JellyfinItemPerson> people;

  /// `true` when the server has lyrics for this audio item.
  final bool hasLyrics;

  /// Genre names.
  final List<String> genres;

  /// User-applied tags.
  final List<String> tags;

  /// Map of image kind (`'Primary'`, `'Backdrop'`, …) to image tag for cache busting.
  final Map<String, String> imageTags;

  /// Image tags for each available backdrop, in display order.
  final List<String> backdropImageTags;

  /// Image tag for the owning album's primary art, for tracks.
  final String? albumPrimaryImageTag;

  /// Map of image kind to blurhash for low-quality previews.
  final Map<String, String> imageBlurHashes;

  /// Aspect ratio of the primary image (width/height).
  final double? primaryImageAspectRatio;

  /// Gain in dB that brings this track to the server's loudness target
  /// (`NormalizationGain`), from Jellyfin's own analysis of the file.
  ///
  /// Jellyfin keeps the measured loudness (LUFS) to itself — no DTO in the
  /// 12.x API carries it, nor any loudness field on `MediaSourceInfo` or
  /// `MediaStream` — and exposes only this gain. It survives a transcode
  /// that drops the file's ReplayGain tags.
  ///
  /// Null unless the library has `EnableLUFSScan` on (a library option,
  /// off by default) and the server's "Audio Normalization" scheduled task
  /// has since run on the item.
  final double? normalizationGain;

  /// Album-level gain in dB (`AlbumNormalizationGain`), inherited from the
  /// album's analysis; see [normalizationGain].
  final double? albumNormalizationGain;

  /// Per-user state (play count, favorite, resume position, …).
  final JellyfinUserData? userData;

  /// Video/photo width in pixels.
  final int? width;

  /// Video/photo height in pixels.
  final int? height;

  /// Ids on other sites (`ProviderIds`), keyed by the server's name for the
  /// site: `Tmdb`, `Imdb`, `Tvdb`, `MusicBrainzAlbum`, … `items.byId` sends
  /// them; a list sends them when `fields` has
  /// [JellyfinItemField.providerIds]. Read-only.
  final Map<String, String> providerIds;

  /// Age rating (`OfficialRating`): `'PG-13'`, `'TV-MA'`, … as the item's
  /// country writes it.
  final String? officialRating;

  /// Average rating by the public (`CommunityRating`), out of 10. The
  /// user's own is [JellyfinUserData.rating].
  final double? communityRating;

  /// Studios with their ids: film studios, TV networks, record labels.
  /// `items.byId` sends them; a list sends them when `fields` has
  /// [JellyfinItemField.studios]. The ids are those
  /// `items.list(studioIds:)` takes.
  final List<JellyfinNameGuidPair> studios;

  /// Taglines, usually one or none. `items.byId` sends them; a list sends
  /// them when `fields` has [JellyfinItemField.taglines].
  final List<String> taglines;

  /// The scrubbing thumbnails the server has generated (`Trickplay`),
  /// keyed by media source id, then by tile width in pixels. `items.byId`
  /// sends it; a list sends it when `fields` has
  /// [JellyfinItemField.trickplay]. Empty for an item without any. Build a
  /// tile URL with `JellyfinTrickplayApi.tileUrl`.
  final Map<String, Map<int, JellyfinTrickplayInfo>> trickplay;

  /// Untouched response body for fields not lifted above.
  ///
  /// `null` unless `JellyfinClient.keepRaw` was on when it was read.
  final Map<String, Object?>? raw;

  /// Builds an item from already-parsed components.
  const JellyfinItem({
    required this.id,
    required this.name,
    required this.albumArtists,
    required this.artists,
    required this.artistItems,
    this.albumArtistItems = const [],
    this.genreItems = const [],
    this.people = const [],
    this.trickplay = const {},
    this.playlistItemId,
    required this.mediaSources,
    required this.mediaStreams,
    required this.isFolder,
    required this.hasLyrics,
    required this.genres,
    required this.tags,
    required this.imageTags,
    required this.backdropImageTags,
    required this.imageBlurHashes,
    this.raw,
    this.type,
    this.mediaType,
    this.collectionType,
    this.sortName,
    this.originalTitle,
    this.overview,
    this.parentId,
    this.seriesId,
    this.seriesName,
    this.seasonId,
    this.seasonName,
    this.albumId,
    this.album,
    this.albumArtist,
    this.indexNumber,
    this.parentIndexNumber,
    this.productionYear,
    this.premiereDate,
    this.dateCreated,
    this.runTimeTicks,
    this.container,
    this.childCount,
    this.recursiveItemCount,
    this.albumCount,
    this.songCount,
    this.artistCount,
    this.musicVideoCount,
    this.movieCount,
    this.seriesCount,
    this.episodeCount,
    this.trailerCount,
    this.programCount,
    this.albumPrimaryImageTag,
    this.primaryImageAspectRatio,
    this.normalizationGain,
    this.albumNormalizationGain,
    this.userData,
    this.width,
    this.height,
    this.providerIds = const {},
    this.officialRating,
    this.communityRating,
    this.studios = const [],
    this.taglines = const [],
  });

  @override
  String toString() => 'JellyfinItem(${type ?? 'item'} $id, $name)';

  /// This item with [userData] in place of its own, and in [raw] too when
  /// it is kept: for an interface that shows a favourite, a played mark or
  /// a position before the server confirms it. `null` takes the user data
  /// away.
  ///
  /// ```dart
  /// final shown = item.withUserData(
  ///   (item.userData ?? const JellyfinUserData(
  ///     playCount: 0, isFavorite: false, played: false,
  ///   )).copyWith(isFavorite: true),
  /// );
  /// ```
  JellyfinItem withUserData(JellyfinUserData? userData) => JellyfinItem(
    id: id,
    name: name,
    albumArtists: albumArtists,
    artists: artists,
    artistItems: artistItems,
    albumArtistItems: albumArtistItems,
    genreItems: genreItems,
    people: people,
    trickplay: trickplay,
    playlistItemId: playlistItemId,
    mediaSources: mediaSources,
    mediaStreams: mediaStreams,
    isFolder: isFolder,
    hasLyrics: hasLyrics,
    genres: genres,
    tags: tags,
    imageTags: imageTags,
    backdropImageTags: backdropImageTags,
    imageBlurHashes: imageBlurHashes,
    raw: switch (raw) {
      final raw? => {
        for (final e in raw.entries)
          if (e.key != 'UserData') e.key: e.value,
        'UserData': ?userData?.toJson(),
      },
      null => null,
    },
    type: type,
    mediaType: mediaType,
    collectionType: collectionType,
    sortName: sortName,
    originalTitle: originalTitle,
    overview: overview,
    parentId: parentId,
    seriesId: seriesId,
    seriesName: seriesName,
    seasonId: seasonId,
    seasonName: seasonName,
    albumId: albumId,
    album: album,
    albumArtist: albumArtist,
    indexNumber: indexNumber,
    parentIndexNumber: parentIndexNumber,
    productionYear: productionYear,
    premiereDate: premiereDate,
    dateCreated: dateCreated,
    runTimeTicks: runTimeTicks,
    container: container,
    childCount: childCount,
    recursiveItemCount: recursiveItemCount,
    albumCount: albumCount,
    songCount: songCount,
    artistCount: artistCount,
    musicVideoCount: musicVideoCount,
    movieCount: movieCount,
    seriesCount: seriesCount,
    episodeCount: episodeCount,
    trailerCount: trailerCount,
    programCount: programCount,
    albumPrimaryImageTag: albumPrimaryImageTag,
    primaryImageAspectRatio: primaryImageAspectRatio,
    normalizationGain: normalizationGain,
    albumNormalizationGain: albumNormalizationGain,
    userData: userData,
    width: width,
    height: height,
    providerIds: providerIds,
    officialRating: officialRating,
    communityRating: communityRating,
    studios: studios,
    taglines: taglines,
  );

  /// Decodes a `BaseItemDto` payload, lifting the subset of fields used by music
  /// apps and stashing the rest in [raw].
  factory JellyfinItem.fromJson(Map<String, Object?> json) {
    final mediaSources = asObjectList(
      json['MediaSources'],
      JellyfinMediaSource.fromJson,
    );
    return JellyfinItem(
      id: asString(json['Id']) ?? '',
      name: asString(json['Name']) ?? '',
      type: asString(json['Type']),
      mediaType: asString(json['MediaType']),
      collectionType: asString(json['CollectionType']),
      sortName: asString(json['SortName']),
      originalTitle: asString(json['OriginalTitle']),
      overview: asString(json['Overview']),
      parentId: asString(json['ParentId']),
      seriesId: asString(json['SeriesId']),
      seriesName: asString(json['SeriesName']),
      seasonId: asString(json['SeasonId']),
      seasonName: asString(json['SeasonName']),
      albumId: asString(json['AlbumId']),
      album: asString(json['Album']),
      albumArtist: asString(json['AlbumArtist']),
      albumArtists: fieldStrings(json['AlbumArtists'], 'Name'),
      artists: asStringList(json['Artists']),
      artistItems: asObjectList(
        json['ArtistItems'],
        JellyfinArtistRef.fromJson,
      ),
      albumArtistItems: asObjectList(
        json['AlbumArtists'],
        JellyfinArtistRef.fromJson,
      ),
      genreItems: asObjectList(
        json['GenreItems'],
        JellyfinNameGuidPair.fromJson,
      ),
      playlistItemId: switch (asString(json['PlaylistItemId'])) {
        final String id => JellyfinPlaylistEntryId(id),
        null => null,
      },
      indexNumber: asInt(json['IndexNumber']),
      parentIndexNumber: asInt(json['ParentIndexNumber']),
      productionYear: asInt(json['ProductionYear']),
      premiereDate: asUtcDateTime(json['PremiereDate']),
      dateCreated: asUtcDateTime(json['DateCreated']),
      runTimeTicks: asInt(json['RunTimeTicks']),
      container: asString(json['Container']),
      mediaSources: mediaSources,
      mediaStreams: _streams(json, mediaSources),
      isFolder: json['IsFolder'] == true,
      childCount: asInt(json['ChildCount']),
      recursiveItemCount: asInt(json['RecursiveItemCount']),
      albumCount: asInt(json['AlbumCount']),
      songCount: asInt(json['SongCount']),
      artistCount: asInt(json['ArtistCount']),
      musicVideoCount: asInt(json['MusicVideoCount']),
      movieCount: asInt(json['MovieCount']),
      seriesCount: asInt(json['SeriesCount']),
      episodeCount: asInt(json['EpisodeCount']),
      trailerCount: asInt(json['TrailerCount']),
      programCount: asInt(json['ProgramCount']),
      people: asObjectList(json['People'], JellyfinItemPerson.fromJson),
      trickplay: _trickplay(json['Trickplay']),
      hasLyrics: json['HasLyrics'] == true,
      genres: asStringList(json['Genres']),
      tags: asStringList(json['Tags']),
      imageTags: asStringMap(json['ImageTags']),
      backdropImageTags: asStringList(json['BackdropImageTags']),
      albumPrimaryImageTag: asString(json['AlbumPrimaryImageTag']),
      imageBlurHashes: _flattenBlurHashes(json['ImageBlurHashes']),
      primaryImageAspectRatio: asDouble(json['PrimaryImageAspectRatio']),
      normalizationGain: asDouble(json['NormalizationGain']),
      albumNormalizationGain: asDouble(json['AlbumNormalizationGain']),
      userData: json['UserData'] is Map<String, Object?>
          ? JellyfinUserData.fromJson(json['UserData'] as Map<String, Object?>)
          : null,
      width: asInt(json['Width']),
      height: asInt(json['Height']),
      // Empty on most rows of a list: the constants keep those free.
      providerIds: _filled(json['ProviderIds'])
          ? _SmallMap(json['ProviderIds']! as Map)
          : const {},
      officialRating: asString(json['OfficialRating']),
      communityRating: asDouble(json['CommunityRating']),
      studios: _filled(json['Studios'])
          ? asObjectList(json['Studios'], JellyfinNameGuidPair.fromJson)
          : const [],
      taglines: _filled(json['Taglines'])
          ? asStringList(json['Taglines'])
          : const [],
      raw: kept(json),
    );
  }

  /// The item's `MediaStreams`. The server repeats there the streams of the
  /// first media source, so an entry equal to the one at the same place in
  /// that source is the object already read, which halves what the streams
  /// take in memory. With `raw` kept each is read on its own.
  static List<JellyfinMediaStream> _streams(
    Map<String, Object?> json,
    List<JellyfinMediaSource> sources,
  ) {
    final own = json['MediaStreams'];
    if (own is! List) return [];
    final sent = switch (json['MediaSources']) {
      [{'MediaStreams': final List<Object?> streams}, ...]
          when !keepRawJson &&
              streams.length == sources.first.mediaStreams.length =>
        streams,
      _ => const <Object?>[],
    };
    return [
      for (var i = 0; i < own.length; i++)
        if (own[i] case final Map<String, Object?> stream)
          i < sent.length && _sameEntries(stream, sent[i])
              ? sources.first.mediaStreams[i]
              : JellyfinMediaStream.fromJson(stream),
    ];
  }

  /// Whether [a] and [b] hold the same entries. The JSON is compared, not
  /// the models: reading every field here would keep in a compiled app the
  /// ones it never uses. `false` for a value that is an object or an array.
  static bool _sameEntries(Map<String, Object?> a, Object? b) {
    if (b is! Map<String, Object?> || a.length != b.length) return false;
    for (final key in a.keys) {
      final value = b[key];
      if (value != a[key] || value == null && !b.containsKey(key)) return false;
    }
    return true;
  }

  static bool _filled(Object? v) => switch (v) {
    Map() => v.isNotEmpty,
    List() => v.isNotEmpty,
    _ => false,
  };

  static Map<String, Map<int, JellyfinTrickplayInfo>> _trickplay(Object? v) => {
    if (v is Map)
      for (final MapEntry(key: source, value: byWidth) in v.entries)
        if (source is String && byWidth is Map)
          source: {
            for (final MapEntry(key: width, value: info) in byWidth.entries)
              if (asInt(width) case final int w
                  when info is Map<String, Object?>)
                w: JellyfinTrickplayInfo.fromJson(info),
          },
  };

  /// How long the item plays, from [runTimeTicks]; `null` when the server
  /// does not say.
  Duration? get duration => asTicksDuration(runTimeTicks);

  /// Duration in milliseconds, computed from [runTimeTicks].
  int? get durationMs =>
      runTimeTicks == null ? null : (runTimeTicks! / 10000).round();

  /// Shorthand for `userData?.isFavorite ?? false`.
  bool get isFavorite => userData?.isFavorite ?? false;

  /// `true` when this item plays as audio.
  bool get isAudio => mediaType == 'Audio' || type == JellyfinItemKind.audio;

  /// Tag of the item's own primary image (`ImageTags.Primary`), or `null`.
  String? get primaryImageTag => imageTags['Primary'];

  /// The id whose primary image is this item's cover: the item itself when
  /// it has one, else its album (a track without art of its own), else
  /// `null`.
  String? get artworkItemId => primaryImageTag != null
      ? id
      : albumPrimaryImageTag != null
      ? albumId
      : null;

  /// Version of the cover named by [artworkItemId]: the image tag Jellyfin
  /// recomputes whenever the picture changes. Put it in an artwork cache
  /// key — and pass it as `tag` to [JellyfinImagesApi.url] — so a cover
  /// replaced on the server is fetched again. Needs no `fields`: the
  /// server sends `ImageTags` and, on tracks, `AlbumPrimaryImageTag`
  /// unasked (verified on 12.0). With `enableImages: false` it leaves out
  /// `ImageTags` but still sends `AlbumPrimaryImageTag` (12.2), so a
  /// track's version stays and an album's is null.
  String? get artworkVersion => primaryImageTag ?? albumPrimaryImageTag;
}

/// One resolution of scrubbing thumbnails (`TrickplayInfoDto`), from
/// [JellyfinItem.trickplay].
///
/// The server packs [tileWidth] × [tileHeight] thumbnails into each tile
/// image, one every [interval], row by row. For a playback position,
/// [thumbnailAt] finds the thumbnail, [tileIndexAt] the tile image that
/// holds it and [tileOffsetAt] its column and row in that tile.
final class JellyfinTrickplayInfo {
  /// Width of one thumbnail in pixels (`Width`); the `width` of the tile
  /// URL.
  final int width;

  /// Height of one thumbnail in pixels (`Height`).
  final int height;

  /// Thumbnails per row of a tile image (`TileWidth`).
  final int tileWidth;

  /// Thumbnails per column of a tile image (`TileHeight`).
  final int tileHeight;

  /// Thumbnails in total (`ThumbnailCount`).
  final int thumbnailCount;

  /// Time between two thumbnails (`Interval`, in milliseconds).
  final Duration interval;

  /// Peak bandwidth of the tile playlist in bits per second (`Bandwidth`).
  final int? bandwidth;

  /// The entry as the server sent it.
  ///
  /// `null` unless `JellyfinClient.keepRaw` was on when it was read.
  final Map<String, Object?>? raw;

  /// Builds trickplay info from already-parsed components.
  const JellyfinTrickplayInfo({
    required this.width,
    required this.height,
    required this.tileWidth,
    required this.tileHeight,
    required this.thumbnailCount,
    required this.interval,
    this.raw,
    this.bandwidth,
  });

  /// Decodes a `TrickplayInfoDto`; a missing number is 0.
  factory JellyfinTrickplayInfo.fromJson(Map<String, Object?> json) =>
      JellyfinTrickplayInfo(
        width: asInt(json['Width']) ?? 0,
        height: asInt(json['Height']) ?? 0,
        tileWidth: asInt(json['TileWidth']) ?? 0,
        tileHeight: asInt(json['TileHeight']) ?? 0,
        thumbnailCount: asInt(json['ThumbnailCount']) ?? 0,
        interval: Duration(milliseconds: asInt(json['Interval']) ?? 0),
        bandwidth: asInt(json['Bandwidth']),
        raw: kept(json),
      );

  /// Thumbnails in one tile image.
  int get thumbnailsPerTile => tileWidth * tileHeight;

  /// The thumbnail shown at [position], counted from 0 across all tiles
  /// and clamped to the first and last one; 0 when the info is
  /// incomplete.
  int thumbnailAt(Duration position) {
    if (interval <= Duration.zero || thumbnailCount <= 0) return 0;
    final i = position.inMilliseconds ~/ interval.inMilliseconds;
    return i.clamp(0, thumbnailCount - 1);
  }

  /// The tile image holding the thumbnail at [position]: the `index` of
  /// the tile URL.
  int tileIndexAt(Duration position) =>
      thumbnailsPerTile <= 0 ? 0 : thumbnailAt(position) ~/ thumbnailsPerTile;

  /// The column and row, from 0, of the thumbnail at [position] in the
  /// tile image [tileIndexAt] names. Multiply by [width] and [height] for
  /// its pixel offset. `(column: 0, row: 0)` when the info is incomplete.
  ({int column, int row}) tileOffsetAt(Duration position) {
    if (thumbnailsPerTile <= 0) return (column: 0, row: 0);
    final inTile = thumbnailAt(position) % thumbnailsPerTile;
    return (column: inTile % tileWidth, row: inTile ~/ tileWidth);
  }
}

/// A few strings by name, read-only: a fifth of the memory of a hash map
/// for the one to four ids an item has.
final class _SmallMap extends UnmodifiableMapBase<String, String> {
  /// Name and value by turns.
  final List<String> _pairs;

  /// The entries of [json] that are strings.
  _SmallMap(Map<Object?, Object?> json)
    : _pairs = List.of([
        for (final MapEntry(:key, :value) in json.entries)
          if (key is String && value is String) ...[key, value],
      ], growable: false);

  @override
  Iterable<String> get keys => [
    for (var i = 0; i < _pairs.length; i += 2) _pairs[i],
  ];

  @override
  String? operator [](Object? key) {
    for (var i = 0; i < _pairs.length; i += 2) {
      if (_pairs[i] == key) return _pairs[i + 1];
    }
    return null;
  }

  @override
  bool containsKey(Object? key) => this[key] != null;
}

/// Lightweight artist reference (`{Id, Name}`) used inside [JellyfinItem.artistItems].
final class JellyfinArtistRef {
  /// Artist id.
  final String id;

  /// Artist display name.
  final String name;

  /// Builds an artist reference from already-parsed components.
  const JellyfinArtistRef({required this.id, required this.name});

  /// Decodes a `{Id, Name}` artist reference.
  factory JellyfinArtistRef.fromJson(Map<String, Object?> json) =>
      JellyfinArtistRef(
        id: asString(json['Id']) ?? '',
        name: asString(json['Name']) ?? '',
      );
}

/// A person credited on a [JellyfinItem] (`BaseItemPerson`), from
/// [JellyfinItem.people].
final class JellyfinItemPerson {
  /// Person id — an artist's id for music credits.
  final String id;

  /// Display name.
  final String name;

  /// The part played, for actors; empty or null otherwise.
  final String? role;

  /// The credit's `PersonKind`: `'Actor'`, `'Director'`, `'Composer'`,
  /// `'Artist'`, `'AlbumArtist'`, `'Lyricist'`, … (the server's default
  /// is `'Unknown'`).
  final String? type;

  /// Tag of the person's primary image, or null when there is none.
  final String? primaryImageTag;

  /// Builds a person credit from already-parsed components.
  const JellyfinItemPerson({
    required this.id,
    required this.name,
    this.role,
    this.type,
    this.primaryImageTag,
  });

  /// Decodes a `{Name, Id, Role, Type, PrimaryImageTag}` entry.
  factory JellyfinItemPerson.fromJson(Map<String, Object?> json) =>
      JellyfinItemPerson(
        id: asString(json['Id']) ?? '',
        name: asString(json['Name']) ?? '',
        role: asString(json['Role']),
        type: asString(json['Type']),
        primaryImageTag: asString(json['PrimaryImageTag']),
      );
}

/// One playable variant of a [JellyfinItem] (`MediaSourceInfo`).
final class JellyfinMediaSource {
  /// Media source id; pass back to `/PlaybackInfo` and reporting endpoints.
  final String id;

  /// Display name (`Name`): what tells the versions of a film apart.
  final String? name;

  /// Server-local file path, when exposed by the server.
  final String? path;

  /// The container of the file: `'mp4'`, `'m4a'`, `'flac'`.
  final String? container;

  /// Overall bitrate in bits per second.
  final int? bitrate;

  /// File size in bytes.
  final int? size;

  /// Duration in ticks (10_000 per millisecond).
  final int? runTimeTicks;

  /// `true` when the client may stream the file as-is.
  final bool supportsDirectPlay;

  /// `true` when the server can re-mux without re-encoding.
  final bool supportsDirectStream;

  /// `true` when the server is willing to transcode this source.
  final bool supportsTranscoding;

  /// Relative URL (HLS/DASH) for the transcoded stream, when applicable.
  final String? transcodingUrl;

  /// Transport protocol of the transcoded stream (`'hls'`, `'http'`, …).
  final String? transcodingSubProtocol;

  /// Container the transcoded stream is wrapped in.
  final String? transcodingContainer;

  /// Per-source media streams (audio/video/subtitle).
  final List<JellyfinMediaStream> mediaStreams;

  /// [JellyfinMediaStream.index] of the audio the server would play
  /// (`DefaultAudioStreamIndex`).
  final int? defaultAudioStreamIndex;

  /// [JellyfinMediaStream.index] of the subtitles the server would show
  /// (`DefaultSubtitleStreamIndex`); `null` for none, also where the
  /// server says `-1`: a user who turned the subtitles off.
  final int? defaultSubtitleStreamIndex;

  /// Whether the source must be opened before it plays
  /// (`RequiresOpening`), as a live TV channel must.
  final bool requiresOpening;

  /// The token to open it with (`OpenToken`).
  final String? openToken;

  /// The id of the live stream this source belongs to (`LiveStreamId`),
  /// once it is open.
  final String? liveStreamId;

  /// Untouched response body for fields not lifted above.
  ///
  /// `null` unless `JellyfinClient.keepRaw` was on when it was read.
  final Map<String, Object?>? raw;

  /// Builds a media source from already-parsed components.
  const JellyfinMediaSource({
    required this.id,
    required this.supportsDirectPlay,
    required this.supportsDirectStream,
    required this.supportsTranscoding,
    required this.mediaStreams,
    this.raw,
    this.path,
    this.container,
    this.bitrate,
    this.size,
    this.runTimeTicks,
    this.transcodingUrl,
    this.transcodingSubProtocol,
    this.transcodingContainer,
    this.requiresOpening = false,
    this.openToken,
    this.liveStreamId,
    this.name,
    this.defaultAudioStreamIndex,
    this.defaultSubtitleStreamIndex,
  });

  /// Decodes a `MediaSourceInfo` payload.
  factory JellyfinMediaSource.fromJson(Map<String, Object?> json) =>
      JellyfinMediaSource(
        id: asString(json['Id']) ?? '',
        path: asString(json['Path']),
        container: asString(json['Container']),
        bitrate: asInt(json['Bitrate']),
        size: asInt(json['Size']),
        runTimeTicks: asInt(json['RunTimeTicks']),
        supportsDirectPlay: json['SupportsDirectPlay'] == true,
        supportsDirectStream: json['SupportsDirectStream'] == true,
        supportsTranscoding: json['SupportsTranscoding'] == true,
        transcodingUrl: asString(json['TranscodingUrl']),
        transcodingSubProtocol: asString(json['TranscodingSubProtocol']),
        transcodingContainer: asString(json['TranscodingContainer']),
        mediaStreams: asObjectList(
          json['MediaStreams'],
          JellyfinMediaStream.fromJson,
        ),
        requiresOpening: json['RequiresOpening'] == true,
        openToken: asString(json['OpenToken']),
        liveStreamId: asString(json['LiveStreamId']),
        name: asString(json['Name']),
        defaultAudioStreamIndex: _streamIndex(json['DefaultAudioStreamIndex']),
        defaultSubtitleStreamIndex: _streamIndex(
          json['DefaultSubtitleStreamIndex'],
        ),
        raw: kept(json),
      );
}

/// One audio/video/subtitle/lyrics stream inside a [JellyfinMediaSource].
final class JellyfinMediaStream {
  /// Zero-based stream index within the source.
  final int? index;

  /// `Audio | Video | Subtitle | EmbeddedImage | Data | Lyric`.
  final String? type;

  /// Codec name (`'h264'`, `'flac'`, `'opus'`, …).
  final String? codec;

  /// BCP-47 / ISO 639 language tag.
  final String? language;

  /// Channel count, for audio streams.
  final int? channels;

  /// Sample rate in Hz, for audio streams.
  final int? sampleRate;

  /// Stream bitrate in bits per second.
  final int? bitRate;

  /// Bit depth, for audio/video streams.
  final int? bitDepth;

  /// Server-side stream title.
  final String? title;

  /// `true` when the server marks this stream as the default for its type.
  final bool isDefault;

  /// The label the server makes for a track menu (`DisplayTitle`), such as
  /// `'English - AC3 - 5.1'`. For the title stored in the file, see [title].
  final String? displayTitle;

  /// `true` for subtitles to show even when the user has them off: signs,
  /// or dialogue in another language.
  final bool isForced;

  /// `true` when the stream is a file of its own beside the video, not
  /// inside it.
  final bool isExternal;

  /// `true` for subtitles or audio made for the hearing impaired.
  final bool isHearingImpaired;

  /// Speaker layout (`'stereo'`, `'5.1'`, …), for audio streams.
  final String? channelLayout;

  /// Width in pixels, for video streams and embedded images.
  final int? width;

  /// Height in pixels, for video streams and embedded images.
  final int? height;

  /// `'SDR'` or `'HDR'`, for video streams. `null` when the server does not
  /// know (it sends `Unknown`), as for every other kind of stream.
  final String? videoRange;

  /// Untouched response body for fields not lifted above.
  ///
  /// `null` unless `JellyfinClient.keepRaw` was on when it was read.
  final Map<String, Object?>? raw;

  /// Builds a media stream from already-parsed components.
  const JellyfinMediaStream({
    this.raw,
    this.index,
    this.type,
    this.codec,
    this.language,
    this.channels,
    this.sampleRate,
    this.bitRate,
    this.bitDepth,
    this.title,
    this.isDefault = false,
    this.displayTitle,
    this.isForced = false,
    this.isExternal = false,
    this.isHearingImpaired = false,
    this.channelLayout,
    this.width,
    this.height,
    this.videoRange,
  });

  /// Decodes a `MediaStream` payload.
  factory JellyfinMediaStream.fromJson(Map<String, Object?> json) =>
      JellyfinMediaStream(
        index: asInt(json['Index']),
        type: _word(asString(json['Type'])),
        codec: asString(json['Codec']),
        language: asString(json['Language']),
        channels: asInt(json['Channels']),
        sampleRate: asInt(json['SampleRate']),
        bitRate: asInt(json['BitRate']),
        bitDepth: asInt(json['BitDepth']),
        title: asString(json['Title']),
        isDefault: json['IsDefault'] == true,
        displayTitle: asString(json['DisplayTitle']),
        isForced: json['IsForced'] == true,
        isExternal: json['IsExternal'] == true,
        isHearingImpaired: json['IsHearingImpaired'] == true,
        channelLayout: _word(asString(json['ChannelLayout'])),
        width: asInt(json['Width']),
        height: asInt(json['Height']),
        videoRange: switch (asString(json['VideoRange'])) {
          'Unknown' => null,
          final range => range,
        },
        raw: kept(json),
      );

  /// [text] as a constant when it is a common [type] or [channelLayout], so
  /// the streams of a page do not each hold a copy of the word.
  static String? _word(String? text) => switch (text) {
    'Audio' => 'Audio',
    'Video' => 'Video',
    'Subtitle' => 'Subtitle',
    'EmbeddedImage' => 'EmbeddedImage',
    'stereo' => 'stereo',
    'mono' => 'mono',
    '5.1' => '5.1',
    '7.1' => '7.1',
    _ => text,
  };

  /// `true` when this stream carries audio.
  bool get isAudio => type == 'Audio';

  /// `true` when this stream carries video.
  bool get isVideo => type == 'Video';

  /// `true` when this stream carries subtitles.
  bool get isSubtitle => type == 'Subtitle';

  /// `true` when this stream carries lyrics (spec enum value `'Lyric'`).
  bool get isLyrics => type == 'Lyric';

  /// `true` when this stream is an embedded image (cover art).
  bool get isEmbeddedImage => type == 'EmbeddedImage';

  /// `true` when this stream carries auxiliary data.
  bool get isData => type == 'Data';
}

/// Per-user state attached to a [JellyfinItem] (`UserItemDataDto`).
final class JellyfinUserData {
  /// Resume position in ticks (10_000 per millisecond).
  final int? playbackPositionTicks;

  /// Number of completed plays.
  final int playCount;

  /// `true` when the user has favourited this item.
  final bool isFavorite;

  /// Tri-state thumb rating: `true` like, `false` dislike, `null` unrated.
  final bool? likes;

  /// Last time the user played this item, in UTC.
  final DateTime? lastPlayedDate;

  /// `true` when the user has marked this item as fully played.
  final bool played;

  /// Server-side key used by scrobbling integrations.
  final String? key;

  /// The user's own rating, when one was set (`Rating`).
  final double? rating;

  /// Items below this one not played yet (`UnplayedItemCount`), for
  /// folders such as a series or a season: the number on its badge.
  final int? unplayedItemCount;

  /// The record as the server sent it; `null` for one built in code.
  ///
  /// `null` unless `JellyfinClient.keepRaw` was on when it was read.
  final Map<String, Object?>? raw;

  /// Builds a user-data record from already-parsed components.
  const JellyfinUserData({
    required this.playCount,
    required this.isFavorite,
    required this.played,
    this.playbackPositionTicks,
    this.likes,
    this.lastPlayedDate,
    this.key,
    this.rating,
    this.unplayedItemCount,
    this.raw,
  });

  @override
  String toString() =>
      'JellyfinUserData(played: $played, playCount: $playCount, '
      'isFavorite: $isFavorite, position: $position)';

  /// Where to resume, from [playbackPositionTicks]; `null` when the server
  /// does not say.
  Duration? get position => asTicksDuration(playbackPositionTicks);

  /// A copy with the given fields replaced, for an interface that shows a
  /// change before the server confirms it. A field cannot be set to
  /// `null` this way. [raw] is kept as it came: [toJson] writes the
  /// fields over it.
  ///
  /// [likes] and [rating] follow each other as they do on the server: a
  /// rated record that changes [likes] alone is rated 10 or 1, and a new
  /// [rating] alone is a like from 6.5 up.
  JellyfinUserData copyWith({
    int? playbackPositionTicks,
    int? playCount,
    bool? isFavorite,
    bool? likes,
    DateTime? lastPlayedDate,
    bool? played,
    String? key,
    double? rating,
    int? unplayedItemCount,
  }) => JellyfinUserData(
    playbackPositionTicks: playbackPositionTicks ?? this.playbackPositionTicks,
    playCount: playCount ?? this.playCount,
    isFavorite: isFavorite ?? this.isFavorite,
    likes: likes ?? (rating == null ? this.likes : rating >= 6.5),
    lastPlayedDate: lastPlayedDate ?? this.lastPlayedDate,
    played: played ?? this.played,
    key: key ?? this.key,
    rating:
        rating ??
        (likes == null || likes == this.likes || this.rating == null
            ? this.rating
            : likes
            ? 10
            : 1),
    unplayedItemCount: unplayedItemCount ?? this.unplayedItemCount,
    raw: raw,
  );

  /// The record as a `UserItemDataDto`: [raw] with the fields above
  /// written over it, and those that are `null` left out.
  Map<String, Object?> toJson() => {
    for (final e in raw?.entries ?? const <MapEntry<String, Object?>>[])
      if (!_userDataKeys.contains(e.key)) e.key: e.value,
    'PlaybackPositionTicks': ?playbackPositionTicks,
    'PlayCount': playCount,
    'IsFavorite': isFavorite,
    'Likes': ?likes,
    'LastPlayedDate': ?lastPlayedDate?.toUtc().toIso8601String(),
    'Played': played,
    'Key': ?key,
    'Rating': ?rating,
    'UnplayedItemCount': ?unplayedItemCount,
  };

  static const _userDataKeys = {
    'PlaybackPositionTicks',
    'PlayCount',
    'IsFavorite',
    'Likes',
    'LastPlayedDate',
    'Played',
    'Key',
    'Rating',
    'UnplayedItemCount',
  };

  /// Decodes a `UserItemDataDto` payload.
  factory JellyfinUserData.fromJson(Map<String, Object?> json) =>
      JellyfinUserData(
        playbackPositionTicks: asInt(json['PlaybackPositionTicks']),
        playCount: asInt(json['PlayCount']) ?? 0,
        isFavorite: json['IsFavorite'] == true,
        likes: asBool(json['Likes']),
        lastPlayedDate: asUtcDateTime(json['LastPlayedDate']),
        played: json['Played'] == true,
        key: asString(json['Key']),
        rating: asDouble(json['Rating']),
        unplayedItemCount: asInt(json['UnplayedItemCount']),
        raw: kept(json),
      );
}

/// `ImageBlurHashes` shape from server: `{ "Primary": { "<tag>": "<hash>" } }`.
/// We flatten to `{ "Primary": "<hash>" }` (first entry per type) since the
/// tag is already exposed in `ImageTags`.
Map<String, String> _flattenBlurHashes(Object? v) {
  if (v is! Map) return const {};
  final out = <String, String>{};
  v.forEach((typeKey, byTag) {
    if (typeKey is! String || byTag is! Map) return;
    for (final entry in byTag.entries) {
      if (entry.value is String) {
        out[typeKey] = entry.value as String;
        break;
      }
    }
  });
  return out;
}

/// The index of a stream; `null` for the `-1` that stands for none.
int? _streamIndex(Object? v) => switch (asInt(v)) {
  final int index when index >= 0 => index,
  _ => null,
};
