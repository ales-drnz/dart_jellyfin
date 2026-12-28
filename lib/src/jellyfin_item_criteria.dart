// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport 'api/jellyfin_items_api.dart';
library;

import 'jellyfin_vocabulary.dart';

/// The narrower filters of [JellyfinItemsApi.list] and
/// [JellyfinItemsApi.count]: ratings, dates, picture size, what a video
/// carries and what it lacks.
///
/// ```dart
/// final films = await jf.items.list(
///   includeItemTypes: const [JellyfinItemKind.movie],
///   criteria: const JellyfinItemCriteria(
///     minCommunityRating: 7,
///     hasSubtitles: true,
///     is4K: true,
///   ),
/// );
/// ```
///
/// A field left `null`, or an empty list, does not filter. The fields add
/// up: an item has to match every one. Each was seen to change the answer
/// of a Jellyfin 12.4 server, except where its description says otherwise.
///
/// {@category Library}
final class JellyfinItemCriteria {
  /// The item with this id, with the one before and the one after it in the
  /// order of the answer, which has all three. Set `parentId` too, or the
  /// neighbour can be of another series or album.
  final String? adjacentTo;

  /// Leaves out the music of these artists.
  final List<String> excludeArtistIds;

  /// Names that sort at this text or after it. With [nameLessThan] it
  /// gives one stretch of the alphabet.
  final String? nameStartsWithOrGreater;

  /// Names that sort before this text.
  final String? nameLessThan;

  /// Items that credit the person with this name. `personIds` of
  /// [JellyfinItemsApi.list] is the same by id.
  final String? person;

  /// How the person of [person] or of `personIds` is credited (`Actor`,
  /// `Director`, …). Without a person the server ignores it.
  final List<String> personTypes;

  /// The number in its season, album or disc: the episode or track number.
  final int? indexNumber;

  /// The number of the parent: the season or the disc.
  final int? parentIndexNumber;

  /// Series that are running, have ended or are still to come.
  final List<JellyfinSeriesStatus> seriesStatus;

  /// `true` for episodes that are still to be broadcast.
  final bool? isUnaired;

  /// `true` for episodes the metadata names and the library does not have.
  final bool? isMissing;

  /// The least community rating, from 0 to 10.
  final double? minCommunityRating;

  /// The mildest parental rating to list, such as `PG-13`. An item without a
  /// rating passes.
  final String? minOfficialRating;

  /// The strictest parental rating to list, such as `PG-13`.
  final String? maxOfficialRating;

  /// Whether the item has a parental rating (`OfficialRating`).
  final bool? hasOfficialRating;

  /// `false` for the items whose parental rating the server cannot place on
  /// its scale. `true` narrows nothing on 12.4.
  final bool? hasParentalRating;

  /// Released on this day or later.
  final DateTime? minPremiereDate;

  /// Released on this day or earlier.
  final DateTime? maxPremiereDate;

  /// Whose metadata the server saved at this time or later: what changed
  /// since the last time an app looked.
  final DateTime? minDateLastSaved;

  /// Like [minDateLastSaved], for the metadata or the user's own data (a
  /// play, a favourite).
  final DateTime? minDateLastSavedForUser;

  /// Whether the video is high definition.
  final bool? isHd;

  /// `true` for 4K video. `false` finds nothing on 12.4.
  final bool? is4K;

  /// Whether the video is 3D.
  final bool? is3D;

  /// The least width of the video, in pixels.
  final int? minWidth;

  /// The greatest width of the video, in pixels.
  final int? maxWidth;

  /// The least height of the video, in pixels.
  final int? minHeight;

  /// The greatest height of the video, in pixels.
  final int? maxHeight;

  /// What the video is stored as.
  final List<JellyfinVideoType> videoTypes;

  /// With an audio track in one of these languages, as three-letter codes
  /// (`eng`).
  final List<String> audioLanguages;

  /// With subtitles in one of these languages, as three-letter codes.
  final List<String> subtitleLanguages;

  /// Whether the video has subtitles.
  final bool? hasSubtitles;

  /// Whether the item has a trailer.
  final bool? hasTrailer;

  /// Whether the item has extras, such as deleted scenes.
  final bool? hasSpecialFeature;

  /// Whether the item has a theme song.
  final bool? hasThemeSong;

  /// Whether the item has a theme video.
  final bool? hasThemeVideo;

  /// Whether the item has a description.
  final bool? hasOverview;

  /// Whether the item has an IMDb id.
  final bool? hasImdbId;

  /// Whether the item has a TMDB id.
  final bool? hasTmdbId;

  /// Whether the item has a TVDB id.
  final bool? hasTvdbId;

  /// With an image of one of these types, such as `Backdrop`; see the
  /// `type…` constants of `JellyfinImagesApi`.
  final List<String> imageTypes;

  /// Whether the metadata is locked against refreshes.
  final bool? isLocked;

  /// `true` for the placeholders that stand for discs kept on a shelf.
  final bool? isPlaceHolder;

  /// Where the item lives. `[JellyfinLocationType.fileSystem]` leaves out the
  /// items without a file.
  final List<JellyfinLocationType> locationTypes;

  /// `true` answers a collection in place of the films in it.
  final bool? collapseBoxSetItems;

  /// `true` for the live TV programmes marked as films. This and the four
  /// below look only at [JellyfinItemKind.liveTvProgram] items: to list a
  /// library's films, use `includeItemTypes`.
  final bool? isMovie;

  /// `true` for the live TV programmes that belong to a series.
  final bool? isSeries;

  /// `true` for the live TV news.
  final bool? isNews;

  /// `true` for the live TV programmes for children.
  final bool? isKids;

  /// `true` for the live TV sports.
  final bool? isSports;

  /// Filters to add to a list; every one is optional.
  const JellyfinItemCriteria({
    this.adjacentTo,
    this.excludeArtistIds = const [],
    this.nameStartsWithOrGreater,
    this.nameLessThan,
    this.person,
    this.personTypes = const [],
    this.indexNumber,
    this.parentIndexNumber,
    this.seriesStatus = const [],
    this.isUnaired,
    this.isMissing,
    this.minCommunityRating,
    this.minOfficialRating,
    this.maxOfficialRating,
    this.hasOfficialRating,
    this.hasParentalRating,
    this.minPremiereDate,
    this.maxPremiereDate,
    this.minDateLastSaved,
    this.minDateLastSavedForUser,
    this.isHd,
    this.is4K,
    this.is3D,
    this.minWidth,
    this.maxWidth,
    this.minHeight,
    this.maxHeight,
    this.videoTypes = const [],
    this.audioLanguages = const [],
    this.subtitleLanguages = const [],
    this.hasSubtitles,
    this.hasTrailer,
    this.hasSpecialFeature,
    this.hasThemeSong,
    this.hasThemeVideo,
    this.hasOverview,
    this.hasImdbId,
    this.hasTmdbId,
    this.hasTvdbId,
    this.imageTypes = const [],
    this.isLocked,
    this.isPlaceHolder,
    this.locationTypes = const [],
    this.collapseBoxSetItems,
    this.isMovie,
    this.isSeries,
    this.isNews,
    this.isKids,
    this.isSports,
  });
}

/// What [JellyfinItemCriteria] sends. Not exported.
extension JellyfinItemCriteriaQuery on JellyfinItemCriteria {
  /// The query parameters, `null` where there is nothing to ask.
  Map<String, Object?> get query => {
    'adjacentTo': adjacentTo,
    'excludeArtistIds': excludeArtistIds,
    'nameStartsWithOrGreater': nameStartsWithOrGreater,
    'nameLessThan': nameLessThan,
    'person': person,
    'personTypes': personTypes,
    'indexNumber': indexNumber,
    'parentIndexNumber': parentIndexNumber,
    'seriesStatus': seriesStatus,
    'isUnaired': isUnaired,
    'isMissing': isMissing,
    'minCommunityRating': minCommunityRating,
    'minOfficialRating': minOfficialRating,
    'maxOfficialRating': maxOfficialRating,
    'hasOfficialRating': hasOfficialRating,
    'hasParentalRating': hasParentalRating,
    'minPremiereDate': _day(minPremiereDate),
    'maxPremiereDate': _day(maxPremiereDate),
    'minDateLastSaved': _utc(minDateLastSaved),
    'minDateLastSavedForUser': _utc(minDateLastSavedForUser),
    'isHd': isHd,
    'is4K': is4K,
    'is3D': is3D,
    'minWidth': minWidth,
    'maxWidth': maxWidth,
    'minHeight': minHeight,
    'maxHeight': maxHeight,
    'videoTypes': videoTypes,
    'audioLanguages': audioLanguages,
    'subtitleLanguages': subtitleLanguages,
    'hasSubtitles': hasSubtitles,
    'hasTrailer': hasTrailer,
    'hasSpecialFeature': hasSpecialFeature,
    'hasThemeSong': hasThemeSong,
    'hasThemeVideo': hasThemeVideo,
    'hasOverview': hasOverview,
    'hasImdbId': hasImdbId,
    'hasTmdbId': hasTmdbId,
    'hasTvdbId': hasTvdbId,
    'imageTypes': imageTypes,
    'isLocked': isLocked,
    'isPlaceHolder': isPlaceHolder,
    'locationTypes': locationTypes,
    'collapseBoxSetItems': collapseBoxSetItems,
    'isMovie': isMovie,
    'isSeries': isSeries,
    'isNews': isNews,
    'isKids': isKids,
    'isSports': isSports,
  };

  /// The day of [date] as it is written, at midnight UTC: that is how the server
  /// keeps a premiere, which has no time.
  String? _day(DateTime? date) => date == null
      ? null
      : DateTime.utc(date.year, date.month, date.day).toIso8601String();

  static String? _utc(DateTime? at) => at?.toUtc().toIso8601String();
}
