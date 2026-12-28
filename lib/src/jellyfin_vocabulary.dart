// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// The words Jellyfin's list endpoints take — item kinds, fields, sort
/// keys, media types and filters — as types instead of strings.
///
/// Jellyfin ignores a value it does not know and answers with a *wider*
/// result: `includeItemTypes=MusicAlbum` narrows to albums, a misspelt
/// `includeItemTypes=MusicAlbums` lists everything. Typed lists make the
/// misspelling a compile error. Each type is an extension type over the
/// wire string, so a value this package does not list yet (a newer
/// server's) is still one constructor away: `JellyfinItemKind('NewKind')`.
///
/// The constants are the enums of the Jellyfin 12.4 API document.
///
/// @docImport 'api/jellyfin_playback_api.dart';
/// @docImport 'api/jellyfin_sessions_api.dart';
/// @docImport 'jellyfin_models.dart';
library;

/// An item kind (`BaseItemKind`), as sent in `includeItemTypes` and `excludeItemTypes`.
///
/// {@category Library}
extension type const JellyfinItemKind(String wire) implements String {
  /// `AggregateFolder`.
  static const aggregateFolder = JellyfinItemKind('AggregateFolder');

  /// `Audio`.
  static const audio = JellyfinItemKind('Audio');

  /// `AudioBook`.
  static const audioBook = JellyfinItemKind('AudioBook');

  /// `BasePluginFolder`.
  static const basePluginFolder = JellyfinItemKind('BasePluginFolder');

  /// `Book`.
  static const book = JellyfinItemKind('Book');

  /// `BoxSet`.
  static const boxSet = JellyfinItemKind('BoxSet');

  /// `Channel`.
  static const channel = JellyfinItemKind('Channel');

  /// `ChannelFolderItem`.
  static const channelFolderItem = JellyfinItemKind('ChannelFolderItem');

  /// `CollectionFolder`.
  static const collectionFolder = JellyfinItemKind('CollectionFolder');

  /// `Episode`.
  static const episode = JellyfinItemKind('Episode');

  /// `Folder`.
  static const folder = JellyfinItemKind('Folder');

  /// `Genre`.
  static const genre = JellyfinItemKind('Genre');

  /// `ManualPlaylistsFolder`.
  static const manualPlaylistsFolder = JellyfinItemKind(
    'ManualPlaylistsFolder',
  );

  /// `Movie`.
  static const movie = JellyfinItemKind('Movie');

  /// `LiveTvChannel`.
  static const liveTvChannel = JellyfinItemKind('LiveTvChannel');

  /// `LiveTvProgram`.
  static const liveTvProgram = JellyfinItemKind('LiveTvProgram');

  /// `MusicAlbum`.
  static const musicAlbum = JellyfinItemKind('MusicAlbum');

  /// `MusicArtist`.
  static const musicArtist = JellyfinItemKind('MusicArtist');

  /// `MusicGenre`.
  static const musicGenre = JellyfinItemKind('MusicGenre');

  /// `MusicVideo`.
  static const musicVideo = JellyfinItemKind('MusicVideo');

  /// `Person`.
  static const person = JellyfinItemKind('Person');

  /// `Photo`.
  static const photo = JellyfinItemKind('Photo');

  /// `PhotoAlbum`.
  static const photoAlbum = JellyfinItemKind('PhotoAlbum');

  /// `Playlist`.
  static const playlist = JellyfinItemKind('Playlist');

  /// `PlaylistsFolder`.
  static const playlistsFolder = JellyfinItemKind('PlaylistsFolder');

  /// `Program`.
  static const program = JellyfinItemKind('Program');

  /// `Recording`.
  static const recording = JellyfinItemKind('Recording');

  /// `Season`.
  static const season = JellyfinItemKind('Season');

  /// `Series`.
  static const series = JellyfinItemKind('Series');

  /// `Studio`.
  static const studio = JellyfinItemKind('Studio');

  /// `Trailer`.
  static const trailer = JellyfinItemKind('Trailer');

  /// `TvChannel`.
  static const tvChannel = JellyfinItemKind('TvChannel');

  /// `TvProgram`.
  static const tvProgram = JellyfinItemKind('TvProgram');

  /// `UserRootFolder`.
  static const userRootFolder = JellyfinItemKind('UserRootFolder');

  /// `UserView`.
  static const userView = JellyfinItemKind('UserView');

  /// `Video`.
  static const video = JellyfinItemKind('Video');

  /// `Year`.
  static const year = JellyfinItemKind('Year');
}

/// A field to include in the answer (`ItemFields`), as sent in `fields`.
///
/// {@category Library}
extension type const JellyfinItemField(String wire) implements String {
  /// `AirTime`.
  static const airTime = JellyfinItemField('AirTime');

  /// `CanDelete`.
  static const canDelete = JellyfinItemField('CanDelete');

  /// `CanDownload`.
  static const canDownload = JellyfinItemField('CanDownload');

  /// `ChannelInfo`.
  static const channelInfo = JellyfinItemField('ChannelInfo');

  /// `Chapters`.
  static const chapters = JellyfinItemField('Chapters');

  /// `Trickplay`.
  static const trickplay = JellyfinItemField('Trickplay');

  /// `ChildCount`.
  static const childCount = JellyfinItemField('ChildCount');

  /// `CumulativeRunTimeTicks`.
  static const cumulativeRunTimeTicks = JellyfinItemField(
    'CumulativeRunTimeTicks',
  );

  /// `CustomRating`.
  static const customRating = JellyfinItemField('CustomRating');

  /// `DateCreated`.
  static const dateCreated = JellyfinItemField('DateCreated');

  /// `DateLastMediaAdded`.
  static const dateLastMediaAdded = JellyfinItemField('DateLastMediaAdded');

  /// `DisplayPreferencesId`.
  static const displayPreferencesId = JellyfinItemField('DisplayPreferencesId');

  /// `Etag`.
  static const etag = JellyfinItemField('Etag');

  /// `ExternalUrls`.
  static const externalUrls = JellyfinItemField('ExternalUrls');

  /// `Genres`.
  static const genres = JellyfinItemField('Genres');

  /// `ItemCounts`.
  static const itemCounts = JellyfinItemField('ItemCounts');

  /// `MediaSourceCount`.
  static const mediaSourceCount = JellyfinItemField('MediaSourceCount');

  /// `MediaSources`.
  static const mediaSources = JellyfinItemField('MediaSources');

  /// `OriginalTitle`.
  static const originalTitle = JellyfinItemField('OriginalTitle');

  /// `Overview`.
  static const overview = JellyfinItemField('Overview');

  /// `ParentId`.
  static const parentId = JellyfinItemField('ParentId');

  /// `Path`.
  static const path = JellyfinItemField('Path');

  /// `People`.
  static const people = JellyfinItemField('People');

  /// `PlayAccess`.
  static const playAccess = JellyfinItemField('PlayAccess');

  /// `ProductionLocations`.
  static const productionLocations = JellyfinItemField('ProductionLocations');

  /// `ProviderIds`.
  static const providerIds = JellyfinItemField('ProviderIds');

  /// `PrimaryImageAspectRatio`.
  static const primaryImageAspectRatio = JellyfinItemField(
    'PrimaryImageAspectRatio',
  );

  /// `RecursiveItemCount`.
  static const recursiveItemCount = JellyfinItemField('RecursiveItemCount');

  /// `Settings`.
  static const settings = JellyfinItemField('Settings');

  /// `SeriesStudio`.
  static const seriesStudio = JellyfinItemField('SeriesStudio');

  /// `SortName`.
  static const sortName = JellyfinItemField('SortName');

  /// `SpecialEpisodeNumbers`.
  static const specialEpisodeNumbers = JellyfinItemField(
    'SpecialEpisodeNumbers',
  );

  /// `Studios`.
  static const studios = JellyfinItemField('Studios');

  /// `Taglines`.
  static const taglines = JellyfinItemField('Taglines');

  /// `Tags`.
  static const tags = JellyfinItemField('Tags');

  /// `RemoteTrailers`.
  static const remoteTrailers = JellyfinItemField('RemoteTrailers');

  /// `MediaStreams`.
  static const mediaStreams = JellyfinItemField('MediaStreams');

  /// `SeasonUserData`.
  static const seasonUserData = JellyfinItemField('SeasonUserData');

  /// `DateLastRefreshed`.
  static const dateLastRefreshed = JellyfinItemField('DateLastRefreshed');

  /// `DateLastSaved`.
  static const dateLastSaved = JellyfinItemField('DateLastSaved');

  /// `RefreshState`.
  static const refreshState = JellyfinItemField('RefreshState');

  /// `ChannelImage`.
  static const channelImage = JellyfinItemField('ChannelImage');

  /// `EnableMediaSourceDisplay`.
  static const enableMediaSourceDisplay = JellyfinItemField(
    'EnableMediaSourceDisplay',
  );

  /// `Width`.
  static const width = JellyfinItemField('Width');

  /// `Height`.
  static const height = JellyfinItemField('Height');

  /// `ExtraIds`.
  static const extraIds = JellyfinItemField('ExtraIds');

  /// `LocalTrailerCount`.
  static const localTrailerCount = JellyfinItemField('LocalTrailerCount');

  /// `IsHD`.
  static const isHD = JellyfinItemField('IsHD');

  /// `SpecialFeatureCount`.
  static const specialFeatureCount = JellyfinItemField('SpecialFeatureCount');
}

/// A sort key (`ItemSortBy`), as sent in `sortBy`.
///
/// {@category Library}
extension type const JellyfinSortField(String wire) implements String {
  /// `Default`.
  static const defaultOrder = JellyfinSortField('Default');

  /// `AiredEpisodeOrder`.
  static const airedEpisodeOrder = JellyfinSortField('AiredEpisodeOrder');

  /// `Album`.
  static const album = JellyfinSortField('Album');

  /// `AlbumArtist`.
  static const albumArtist = JellyfinSortField('AlbumArtist');

  /// `Artist`.
  static const artist = JellyfinSortField('Artist');

  /// `DateCreated`.
  static const dateCreated = JellyfinSortField('DateCreated');

  /// `OfficialRating`.
  static const officialRating = JellyfinSortField('OfficialRating');

  /// `DatePlayed`.
  static const datePlayed = JellyfinSortField('DatePlayed');

  /// `PremiereDate`.
  static const premiereDate = JellyfinSortField('PremiereDate');

  /// `StartDate`.
  static const startDate = JellyfinSortField('StartDate');

  /// `SortName`.
  static const sortName = JellyfinSortField('SortName');

  /// `Name`.
  static const name = JellyfinSortField('Name');

  /// `Random`.
  static const random = JellyfinSortField('Random');

  /// `Runtime`.
  static const runtime = JellyfinSortField('Runtime');

  /// `CommunityRating`.
  static const communityRating = JellyfinSortField('CommunityRating');

  /// `ProductionYear`.
  static const productionYear = JellyfinSortField('ProductionYear');

  /// `PlayCount`.
  static const playCount = JellyfinSortField('PlayCount');

  /// `CriticRating`.
  static const criticRating = JellyfinSortField('CriticRating');

  /// `IsFolder`.
  static const isFolder = JellyfinSortField('IsFolder');

  /// `IsUnplayed`.
  static const isUnplayed = JellyfinSortField('IsUnplayed');

  /// `IsPlayed`.
  static const isPlayed = JellyfinSortField('IsPlayed');

  /// `SeriesSortName`.
  static const seriesSortName = JellyfinSortField('SeriesSortName');

  /// `VideoBitRate`.
  static const videoBitRate = JellyfinSortField('VideoBitRate');

  /// `AirTime`.
  static const airTime = JellyfinSortField('AirTime');

  /// `Studio`.
  static const studio = JellyfinSortField('Studio');

  /// `IsFavoriteOrLiked`.
  static const isFavoriteOrLiked = JellyfinSortField('IsFavoriteOrLiked');

  /// `DateLastContentAdded`.
  static const dateLastContentAdded = JellyfinSortField('DateLastContentAdded');

  /// `SeriesDatePlayed`.
  static const seriesDatePlayed = JellyfinSortField('SeriesDatePlayed');

  /// `ParentIndexNumber`.
  static const parentIndexNumber = JellyfinSortField('ParentIndexNumber');

  /// `IndexNumber`.
  static const indexNumber = JellyfinSortField('IndexNumber');
}

/// A media type (`MediaType`), as sent in `mediaTypes`.
///
/// {@category Library}
extension type const JellyfinMediaType(String wire) implements String {
  /// `Unknown`.
  static const unknown = JellyfinMediaType('Unknown');

  /// `Video`.
  static const video = JellyfinMediaType('Video');

  /// `Audio`.
  static const audio = JellyfinMediaType('Audio');

  /// `Photo`.
  static const photo = JellyfinMediaType('Photo');

  /// `Book`.
  static const book = JellyfinMediaType('Book');
}

/// A filter (`ItemFilter`), as sent in `filters`.
///
/// {@category Library}
extension type const JellyfinItemFilter(String wire) implements String {
  /// `IsFolder`.
  static const isFolder = JellyfinItemFilter('IsFolder');

  /// `IsNotFolder`.
  static const isNotFolder = JellyfinItemFilter('IsNotFolder');

  /// `IsUnplayed`.
  static const isUnplayed = JellyfinItemFilter('IsUnplayed');

  /// `IsPlayed`.
  static const isPlayed = JellyfinItemFilter('IsPlayed');

  /// `IsFavorite`.
  static const isFavorite = JellyfinItemFilter('IsFavorite');

  /// `IsResumable`.
  static const isResumable = JellyfinItemFilter('IsResumable');

  /// `Likes`.
  static const likes = JellyfinItemFilter('Likes');

  /// `Dislikes`.
  static const dislikes = JellyfinItemFilter('Dislikes');

  /// `IsFavoriteOrLikes`.
  static const isFavoriteOrLikes = JellyfinItemFilter('IsFavoriteOrLikes');
}

/// String constants for `play(playCommand: …)`.
abstract final class JellyfinPlayCommand {
  /// Start playing the items immediately, replacing the queue.
  static const playNow = 'PlayNow';

  /// Insert the items to play right after the current one.
  static const playNext = 'PlayNext';

  /// Append the items to the end of the queue.
  static const playLast = 'PlayLast';

  /// Start an instant mix seeded from the items.
  static const playInstantMix = 'PlayInstantMix';

  /// Shuffle the items and play them.
  static const playShuffle = 'PlayShuffle';
}

/// String constants for `sendPlaystateCommand(command: …)`.
abstract final class JellyfinPlaystateCommand {
  /// Stop playback.
  static const stop = 'Stop';

  /// Pause playback.
  static const pause = 'Pause';

  /// Resume from pause.
  static const unpause = 'Unpause';

  /// Skip to the next track in the queue.
  static const nextTrack = 'NextTrack';

  /// Jump back to the previous track.
  static const previousTrack = 'PreviousTrack';

  /// Seek to `seekPositionTicks`.
  static const seek = 'Seek';

  /// Rewind a small fixed amount.
  static const rewind = 'Rewind';

  /// Fast-forward a small fixed amount.
  static const fastForward = 'FastForward';

  /// Toggle between play and pause.
  static const playPause = 'PlayPause';
}

/// String constants for `sendCommand(command: …)`.
abstract final class JellyfinGeneralCommand {
  /// Increase volume one notch.
  static const volumeUp = 'VolumeUp';

  /// Decrease volume one notch.
  static const volumeDown = 'VolumeDown';

  /// Mute audio.
  static const mute = 'Mute';

  /// Unmute audio.
  static const unmute = 'Unmute';

  /// Toggle the mute state.
  static const toggleMute = 'ToggleMute';

  /// Set absolute volume — requires a `Volume` argument via [JellyfinSessionsApi.sendFullCommand].
  static const setVolume = 'SetVolume';

  /// Switch audio track — requires an `Index` argument.
  static const setAudioStreamIndex = 'SetAudioStreamIndex';

  /// Switch subtitle track — requires an `Index` argument.
  static const setSubtitleStreamIndex = 'SetSubtitleStreamIndex';

  /// Toggle fullscreen mode on the remote client.
  static const toggleFullscreen = 'ToggleFullscreen';

  /// Toggle the on-screen-display / overlay menu.
  static const toggleOsdMenu = 'ToggleOsdMenu';

  /// Show an item's detail page — requires `ItemId`/`ItemType`/`ItemName` arguments.
  static const displayContent = 'DisplayContent';
}

/// How a client plays an item (`PlayMethod`).
enum JellyfinPlayMethod {
  /// The file as it is.
  directPlay('DirectPlay'),

  /// Remuxed into another container, streams copied.
  directStream('DirectStream'),

  /// Re-encoded by the server.
  transcode('Transcode');

  /// The wire value.
  final String wire;

  const JellyfinPlayMethod(this.wire);
}

/// Queue order (`PlaybackOrder`).
enum JellyfinPlaybackOrder {
  /// In order.
  defaultOrder('Default'),

  /// Shuffled.
  shuffle('Shuffle');

  /// The wire value.
  final String wire;

  const JellyfinPlaybackOrder(this.wire);
}

/// Repeat mode (`RepeatMode`).
enum JellyfinRepeatMode {
  /// No repeat.
  none('RepeatNone'),

  /// Repeat the queue.
  all('RepeatAll'),

  /// Repeat the current item.
  one('RepeatOne');

  /// The wire value.
  final String wire;

  const JellyfinRepeatMode(this.wire);
}

/// Canonical [JellyfinMediaSegment.type] values.
abstract final class JellyfinMediaSegmentType {
  /// Unclassified segment.
  static const unknown = 'Unknown';

  /// Commercial break.
  static const commercial = 'Commercial';

  /// "Next on…" or upcoming-content preview.
  static const preview = 'Preview';

  /// Recap of previous episodes.
  static const recap = 'Recap';

  /// Closing/outro sequence.
  static const outro = 'Outro';

  /// Opening/intro sequence.
  static const intro = 'Intro';
}

/// Where a series stands (`SeriesStatus`).
///
/// {@category Library}
extension type const JellyfinSeriesStatus(String wire) implements String {
  /// Still running.
  static const continuing = JellyfinSeriesStatus('Continuing');

  /// Over.
  static const ended = JellyfinSeriesStatus('Ended');

  /// Not broadcast yet.
  static const unreleased = JellyfinSeriesStatus('Unreleased');
}

/// What a video is stored as (`VideoType`).
///
/// {@category Library}
extension type const JellyfinVideoType(String wire) implements String {
  /// A file.
  static const videoFile = JellyfinVideoType('VideoFile');

  /// A disc image.
  static const iso = JellyfinVideoType('Iso');

  /// A DVD folder.
  static const dvd = JellyfinVideoType('Dvd');

  /// A Blu-ray folder.
  static const bluRay = JellyfinVideoType('BluRay');
}

/// Where an item lives (`LocationType`).
///
/// {@category Library}
extension type const JellyfinLocationType(String wire) implements String {
  /// A file of the library.
  static const fileSystem = JellyfinLocationType('FileSystem');

  /// An address elsewhere.
  static const remote = JellyfinLocationType('Remote');

  /// No file: a missing or unaired episode.
  static const virtual = JellyfinLocationType('Virtual');

  /// A file the server cannot reach now.
  static const offline = JellyfinLocationType('Offline');
}

/// A column the activity log is sorted by (`ActivityLogSortBy`).
///
/// {@category System}
extension type const JellyfinActivitySortField(String wire) implements String {
  /// The title of the entry.
  static const name = JellyfinActivitySortField('Name');

  /// The long text. The server spells it `Overiew`.
  static const overview = JellyfinActivitySortField('Overiew');

  /// The short text.
  static const shortOverview = JellyfinActivitySortField('ShortOverview');

  /// The type of the entry.
  static const type = JellyfinActivitySortField('Type');

  /// When it happened.
  static const dateCreated = JellyfinActivitySortField('DateCreated');

  /// The name of the user.
  static const username = JellyfinActivitySortField('Username');

  /// How serious it is.
  static const severity = JellyfinActivitySortField('LogSeverity');
}

/// How serious a log entry is (`LogLevel`).
///
/// {@category System}
extension type const JellyfinLogLevel(String wire) implements String {
  /// `Trace`.
  static const trace = JellyfinLogLevel('Trace');

  /// `Debug`.
  static const debug = JellyfinLogLevel('Debug');

  /// `Information`.
  static const information = JellyfinLogLevel('Information');

  /// `Warning`.
  static const warning = JellyfinLogLevel('Warning');

  /// `Error`.
  static const error = JellyfinLogLevel('Error');

  /// `Critical`.
  static const critical = JellyfinLogLevel('Critical');

  /// `None`.
  static const none = JellyfinLogLevel('None');
}
