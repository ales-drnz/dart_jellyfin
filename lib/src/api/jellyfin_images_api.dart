// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport '../jellyfin_client.dart';
library;

import 'dart:convert';
import 'dart:typed_data';

import '../jellyfin_connection.dart';
import '../jellyfin_models.dart';
import '../jellyfin_parsing.dart';
import '../shared/cancel_token.dart';
import 'jellyfin_query_helpers.dart';
import 'jellyfin_url_helpers.dart';

/// Image URL builders + bytes fetch.
///
/// Jellyfin's image URLs are deterministic: `/Items/{id}/Images/{type}`
/// with a `tag` parameter (the hash from `ImageTags[type]`) for cache
/// busting. Width/height are server-side resize hints, so the response is
/// already sized and needs no client-side scaling; see [url] for the
/// format it comes back in.
///
/// {@category User data and images}
class JellyfinImagesApi {
  /// Front cover / poster — the most common image type.
  static const String typePrimary = 'Primary';

  /// Clear-art / character art overlay.
  static const String typeArt = 'Art';

  /// Wide background / fanart used behind detail pages.
  static const String typeBackdrop = 'Backdrop';

  /// Horizontal text-laden banner.
  static const String typeBanner = 'Banner';

  /// Transparent logo used over the backdrop.
  static const String typeLogo = 'Logo';

  /// Small thumbnail used for menus / lists.
  static const String typeThumb = 'Thumb';

  /// Physical-disc artwork.
  static const String typeDisc = 'Disc';

  /// `format` value for BMP output (`ImageFormat.Bmp`).
  static const String formatBmp = 'Bmp';

  /// `format` value for GIF output (`ImageFormat.Gif`).
  static const String formatGif = 'Gif';

  /// `format` value for JPEG output (`ImageFormat.Jpg`).
  static const String formatJpg = 'Jpg';

  /// `format` value for PNG output (`ImageFormat.Png`).
  static const String formatPng = 'Png';

  /// `format` value for WebP output (`ImageFormat.Webp`).
  static const String formatWebp = 'Webp';

  /// `format` value for SVG output (`ImageFormat.Svg`).
  static const String formatSvg = 'Svg';

  /// The `backgroundColor` forms the server parses (12.2).
  static final RegExp _hexColor = RegExp(
    r'^#?(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$',
  );

  final JellyfinConnection _http;

  /// Wraps a [JellyfinConnection]; obtain through [JellyfinClient].
  JellyfinImagesApi(this._http);

  /// Build a deterministic image URL (`/Items/{itemId}/Images/{type}`).
  ///
  /// `tag` is the hash from `JellyfinItem.imageTags[type]` (see
  /// `JellyfinItem.artworkVersion`) — pass it so the URL changes when the
  /// artwork does and no cache in between can answer with the old image.
  ///
  /// Sizing, as Jellyfin 12.0 was measured to apply it to a 1200×800
  /// source:
  ///
  /// * [maxWidth] / [maxHeight] fit the image *inside* the box, keeping its
  ///   aspect ratio (→ 512×341 for 512/512). This is the pair for a cover
  ///   cache.
  /// * [fillWidth] / [fillHeight] *cover* the box (→ 768×512 for 512/512).
  /// * [width] / [height] force those exact dimensions, stretching the
  ///   image (→ 300×300).
  ///
  /// Format, as measured on Jellyfin 12.2: with no parameter but [tag]
  /// the server sends the stored file as it is. Any processing parameter
  /// — sizing, [quality], [blur], [percentPlayed], [unplayedCount],
  /// [backgroundColor], [foregroundLayer] — makes it re-encode, and without [format] it picks
  /// the output from the request's `Accept` header: WebP when that lists
  /// `image/webp` (as browsers and most image widgets do), JPEG otherwise
  /// (as for [fetch], which asks for JSON). Pass one of the
  /// [formatBmp]/[formatGif]/[formatJpg]/[formatPng]/[formatWebp]/[formatSvg]
  /// constants to choose — `format=Jpg` together with `maxWidth` is
  /// honoured. [quality] (0–100) applies to the lossy formats:
  /// `maxWidth=512&format=Jpg&quality=85` measured 9.8 KB against 22 KB at
  /// the server's default.
  ///
  /// `percentPlayed` (0–100, fractional allowed) and `unplayedCount` ask
  /// the server to bake a watched-progress bar or an unplayed-count badge
  /// into the image; [blur] blurs it by that radius and [backgroundColor]
  /// fills transparency. [foregroundLayer] darkens the image for text to stand
  /// on it: `0.9` hardly, `0.2` a great deal. A `percentPlayed` or a
  /// [foregroundLayer] that is not finite throws [ArgumentError].
  ///
  /// [backgroundColor] is a hex colour — `RGB`, `ARGB`, `RRGGBB` or
  /// `AARRGGBB`, with or without a leading `#` (e.g. `'000000'`). Anything
  /// else throws [ArgumentError]: the server would not fail it, but would
  /// silently drop the sizing too and send the full original.
  ///
  /// The URL carries no token, because the server answers images without
  /// one (verified on 12.4): do not add it, or it ends up in image caches
  /// and logs. A proxy with a login of its own is another matter.
  ///
  /// [itemId] is not checked: where an item may have no cover, build the
  /// URL only when `JellyfinItem.artworkItemId` is not `null`.
  String url({
    required String itemId,
    String type = typePrimary,
    int? imageIndex,
    String? tag,
    int? maxWidth,
    int? maxHeight,
    int? width,
    int? height,
    int? fillWidth,
    int? fillHeight,
    int? quality,
    String? format,
    double? percentPlayed,
    int? unplayedCount,
    int? blur,
    String? backgroundColor,
    double? foregroundLayer,
  }) {
    final qp = _sizing(
      tag: tag,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      width: width,
      height: height,
      fillWidth: fillWidth,
      fillHeight: fillHeight,
      quality: quality,
      format: format,
      percentPlayed: percentPlayed,
      unplayedCount: unplayedCount,
      blur: blur,
      backgroundColor: backgroundColor,
      foregroundLayer: foregroundLayer,
    );
    final indexPart = imageIndex == null ? '' : '/$imageIndex';
    return _http.url('/Items/$itemId/Images/$type$indexPart', qp);
  }

  /// `GET /Items/{itemId}/Images/{imageType}/{imageIndex}/{tag}/{format}/{maxWidth}/{maxHeight}/{percentPlayed}/{unplayedCount}`
  /// — the same image as [url], with everything that shapes it in the
  /// path.
  ///
  /// A cache or CDN that keys on the path alone, or drops query strings,
  /// keeps one entry per size and version this way. Every segment is
  /// required by the route: [tag] is the tag of [itemId]'s image, [format]
  /// one of the `format…` constants, and a [percentPlayed] or
  /// [unplayedCount] of 0 draws no progress bar or badge. With
  /// `JellyfinItem.artworkVersion` as [tag], pass
  /// `JellyfinItem.artworkItemId` as [itemId]: the version may be the
  /// album's. [quality], [blur], [backgroundColor], [foregroundLayer] and
  /// the exact and covering sizes stay in the query, as in [url]. A [percentPlayed] that is not finite throws
  /// [ArgumentError].
  String pathUrl({
    required String itemId,
    required String tag,
    required int maxWidth,
    required int maxHeight,
    String type = typePrimary,
    int imageIndex = 0,
    String format = formatJpg,
    double percentPlayed = 0,
    int unplayedCount = 0,
    int? quality,
    int? blur,
    String? backgroundColor,
    double? foregroundLayer,
    int? width,
    int? height,
    int? fillWidth,
    int? fillHeight,
  }) {
    final qp = _sizing(
      width: width,
      height: height,
      fillWidth: fillWidth,
      fillHeight: fillHeight,
      quality: quality,
      blur: blur,
      backgroundColor: backgroundColor,
      foregroundLayer: foregroundLayer,
    );
    _checkPercent(percentPlayed);
    final played = percentPlayed == percentPlayed.truncateToDouble()
        ? '${percentPlayed.toInt()}'
        : '$percentPlayed';
    final path =
        '/Items/$itemId/Images/$type/$imageIndex/'
        '${Uri.encodeComponent(tag)}/$format/$maxWidth/$maxHeight/'
        '$played/$unplayedCount';
    return _http.url(path, qp);
  }

  /// Fetch image bytes, sized and encoded as with [url]. Returns `null` on
  /// a 404 (the item has no such image) and for an empty [itemId]. Pass a
  /// [cancelToken] to drop the download when the image is no longer wanted.
  Future<Uint8List?> fetch({
    required String itemId,
    String type = typePrimary,
    int? imageIndex,
    String? tag,
    int? maxWidth,
    int? maxHeight,
    int? width,
    int? height,
    int? fillWidth,
    int? fillHeight,
    int? quality,
    String? format,
    JellyfinCancelToken? cancelToken,
  }) async {
    if (itemId.isEmpty) return null;
    final builtUrl = url(
      itemId: seg(itemId),
      type: seg(type),
      imageIndex: imageIndex,
      tag: tag,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      width: width,
      height: height,
      fillWidth: fillWidth,
      fillHeight: fillHeight,
      quality: quality,
      format: format,
    );
    return nullOnNotFound(() async {
      final res = await _http.requestBytes(builtUrl, cancelToken: cancelToken);
      final body = res.data;
      if (body == null || body.isEmpty) return null;
      return body;
    });
  }

  static String _checkColour(String colour) {
    if (_hexColor.hasMatch(colour)) return colour;
    throw ArgumentError.value(
      colour,
      'backgroundColor',
      'not a hex colour (RGB, ARGB, RRGGBB or AARRGGBB, optional #)',
    );
  }

  static double _checkPercent(double value, [String name = 'percentPlayed']) {
    if (value.isFinite) return value;
    throw ArgumentError.value(value, name, 'not finite');
  }

  Map<String, String> _sizing({
    String? tag,
    int? maxWidth,
    int? maxHeight,
    int? width,
    int? height,
    int? fillWidth,
    int? fillHeight,
    int? quality,
    String? format,
    double? percentPlayed,
    int? unplayedCount,
    int? blur,
    String? backgroundColor,
    double? foregroundLayer,
  }) => {
    'tag': ?tag,
    if (maxWidth != null) 'maxWidth': '$maxWidth',
    if (maxHeight != null) 'maxHeight': '$maxHeight',
    if (width != null) 'width': '$width',
    if (height != null) 'height': '$height',
    if (fillWidth != null) 'fillWidth': '$fillWidth',
    if (fillHeight != null) 'fillHeight': '$fillHeight',
    if (quality != null) 'quality': '$quality',
    'format': ?format,
    if (percentPlayed != null)
      'percentPlayed': '${_checkPercent(percentPlayed)}',
    if (unplayedCount != null) 'unplayedCount': '$unplayedCount',
    if (blur != null) 'blur': '$blur',
    if (backgroundColor != null)
      'backgroundColor': _checkColour(backgroundColor),
    if (foregroundLayer != null)
      'foregroundLayer': '${_checkPercent(foregroundLayer, 'foregroundLayer')}',
  };

  // ---------------------------------------------------------------------------
  // Entity image URL builders (Artist / Genre / MusicGenre / Studio / Person)
  // ---------------------------------------------------------------------------

  /// `GET /Artists/{name}/Images/{imageType}/{imageIndex}` — image
  /// for an artist by name. It is sized and drawn on as in [url].
  String artistImageUrl({
    required String artistName,
    String type = typePrimary,
    int imageIndex = 0,
    String? tag,
    int? maxWidth,
    int? maxHeight,
    int? width,
    int? height,
    int? fillWidth,
    int? fillHeight,
    int? quality,
    String? format,
    double? percentPlayed,
    int? unplayedCount,
    int? blur,
    String? backgroundColor,
    double? foregroundLayer,
  }) => _entityImageUrl(
    'Artists',
    artistName,
    type,
    imageIndex,
    tag: tag,
    maxWidth: maxWidth,
    maxHeight: maxHeight,
    width: width,
    height: height,
    fillWidth: fillWidth,
    fillHeight: fillHeight,
    quality: quality,
    format: format,
    percentPlayed: percentPlayed,
    unplayedCount: unplayedCount,
    blur: blur,
    backgroundColor: backgroundColor,
    foregroundLayer: foregroundLayer,
  );

  /// `GET /Genres/{name}/Images/{imageType}[/{imageIndex}]` — the image
  /// of a genre by name; the index is sent when given. It is sized and drawn
  /// on as in [url].
  String genreImageUrl({
    required String genreName,
    String type = typePrimary,
    int? imageIndex,
    String? tag,
    int? maxWidth,
    int? maxHeight,
    int? width,
    int? height,
    int? fillWidth,
    int? fillHeight,
    int? quality,
    String? format,
    double? percentPlayed,
    int? unplayedCount,
    int? blur,
    String? backgroundColor,
    double? foregroundLayer,
  }) => _entityImageUrl(
    'Genres',
    genreName,
    type,
    imageIndex,
    tag: tag,
    maxWidth: maxWidth,
    maxHeight: maxHeight,
    width: width,
    height: height,
    fillWidth: fillWidth,
    fillHeight: fillHeight,
    quality: quality,
    format: format,
    percentPlayed: percentPlayed,
    unplayedCount: unplayedCount,
    blur: blur,
    backgroundColor: backgroundColor,
    foregroundLayer: foregroundLayer,
  );

  /// `GET /MusicGenres/{name}/Images/{imageType}[/{imageIndex}]` — the image
  /// of a music genre by name; the index is sent when given. It is sized and drawn
  /// on as in [url].
  String musicGenreImageUrl({
    required String genreName,
    String type = typePrimary,
    int? imageIndex,
    String? tag,
    int? maxWidth,
    int? maxHeight,
    int? width,
    int? height,
    int? fillWidth,
    int? fillHeight,
    int? quality,
    String? format,
    double? percentPlayed,
    int? unplayedCount,
    int? blur,
    String? backgroundColor,
    double? foregroundLayer,
  }) => _entityImageUrl(
    'MusicGenres',
    genreName,
    type,
    imageIndex,
    tag: tag,
    maxWidth: maxWidth,
    maxHeight: maxHeight,
    width: width,
    height: height,
    fillWidth: fillWidth,
    fillHeight: fillHeight,
    quality: quality,
    format: format,
    percentPlayed: percentPlayed,
    unplayedCount: unplayedCount,
    blur: blur,
    backgroundColor: backgroundColor,
    foregroundLayer: foregroundLayer,
  );

  /// `GET /Studios/{name}/Images/{imageType}[/{imageIndex}]` — the image
  /// of a studio by name; the index is sent when given. It is sized and drawn
  /// on as in [url].
  String studioImageUrl({
    required String studioName,
    String type = typePrimary,
    int? imageIndex,
    String? tag,
    int? maxWidth,
    int? maxHeight,
    int? width,
    int? height,
    int? fillWidth,
    int? fillHeight,
    int? quality,
    String? format,
    double? percentPlayed,
    int? unplayedCount,
    int? blur,
    String? backgroundColor,
    double? foregroundLayer,
  }) => _entityImageUrl(
    'Studios',
    studioName,
    type,
    imageIndex,
    tag: tag,
    maxWidth: maxWidth,
    maxHeight: maxHeight,
    width: width,
    height: height,
    fillWidth: fillWidth,
    fillHeight: fillHeight,
    quality: quality,
    format: format,
    percentPlayed: percentPlayed,
    unplayedCount: unplayedCount,
    blur: blur,
    backgroundColor: backgroundColor,
    foregroundLayer: foregroundLayer,
  );

  /// `GET /Persons/{name}/Images/{imageType}[/{imageIndex}]` — the image
  /// of a person by name; the index is sent when given. It is sized and drawn
  /// on as in [url].
  String personImageUrl({
    required String personName,
    String type = typePrimary,
    int? imageIndex,
    String? tag,
    int? maxWidth,
    int? maxHeight,
    int? width,
    int? height,
    int? fillWidth,
    int? fillHeight,
    int? quality,
    String? format,
    double? percentPlayed,
    int? unplayedCount,
    int? blur,
    String? backgroundColor,
    double? foregroundLayer,
  }) => _entityImageUrl(
    'Persons',
    personName,
    type,
    imageIndex,
    tag: tag,
    maxWidth: maxWidth,
    maxHeight: maxHeight,
    width: width,
    height: height,
    fillWidth: fillWidth,
    fillHeight: fillHeight,
    quality: quality,
    format: format,
    percentPlayed: percentPlayed,
    unplayedCount: unplayedCount,
    blur: blur,
    backgroundColor: backgroundColor,
    foregroundLayer: foregroundLayer,
  );

  // ---------------------------------------------------------------------------
  // User image
  // ---------------------------------------------------------------------------

  /// `GET /UserImage` — URL for the avatar of [userId], or of the
  /// signed-in user when it is left out.
  ///
  /// This operation does not resize: it serves the avatar at its stored
  /// size. The only supported query params are `tag` (cache-busting hash)
  /// and `format` — one of the
  /// [formatBmp]/[formatGif]/[formatJpg]/[formatPng]/[formatWebp]/[formatSvg]
  /// constants.
  String userImageUrl({String? userId, String? tag, String? format}) {
    return _http.url('/UserImage', {
      'userId': userId ?? _http.userId,
      'tag': ?tag,
      'format': ?format,
    });
  }

  /// `POST /UserImage` — upload the current user's avatar.
  /// [body] is the raw image bytes; [contentType] tells the server
  /// the MIME (`image/jpeg`, `image/png`). The bytes are base64-encoded
  /// on the wire — the endpoint reads the body as base64 text, not raw
  /// binary. [userId] names another user, which only an administrator may.
  Future<void> uploadUserImage({
    required Uint8List body,
    String contentType = 'image/jpeg',
    String? userId,
  }) async {
    await _http.request<void>(
      '/UserImage',
      method: 'POST',
      queryParameters: {'userId': ?userId},
      data: base64.encode(body),
      extraHeaders: {'Content-Type': contentType},
    );
  }

  /// `DELETE /UserImage` — remove the current user's avatar, or the one of
  /// [userId], which only an administrator may.
  Future<void> deleteUserImage({String? userId}) async {
    await _http.request<void>(
      '/UserImage',
      method: 'DELETE',
      queryParameters: {'userId': ?userId},
    );
  }

  // ---------------------------------------------------------------------------
  // Item image management (upload / delete / reorder / list)
  // ---------------------------------------------------------------------------

  /// `GET /Items/{itemId}/Images` — list every image the item has, each
  /// a [JellyfinImageInfo] (type, index, tag, path, width, height).
  Future<List<JellyfinImageInfo>> listItemImages({
    required String itemId,
  }) async => _http.requestJson(
    '/Items/${seg(itemId)}/Images',
    listOf(JellyfinImageInfo.fromJson),
  );

  /// `POST /Items/{itemId}/Images/{imageType}[/{imageIndex}]` —
  /// upload a new image for the item. [body] is the raw image bytes,
  /// base64-encoded on the wire (the endpoint reads the body as base64
  /// text, not raw binary).
  Future<void> setItemImage({
    required String itemId,
    required String imageType,
    int? imageIndex,
    required Uint8List body,
    String contentType = 'image/jpeg',
  }) async {
    final path = imageIndex == null
        ? '/Items/${seg(itemId)}/Images/${seg(imageType)}'
        : '/Items/${seg(itemId)}/Images/${seg(imageType)}/$imageIndex';
    await _http.request<void>(
      path,
      method: 'POST',
      data: base64.encode(body),
      extraHeaders: {'Content-Type': contentType},
    );
  }

  /// `DELETE /Items/{itemId}/Images/{imageType}[/{imageIndex}]` —
  /// remove an item image.
  Future<void> deleteItemImage({
    required String itemId,
    required String imageType,
    int? imageIndex,
  }) async {
    final path = imageIndex == null
        ? '/Items/${seg(itemId)}/Images/${seg(imageType)}'
        : '/Items/${seg(itemId)}/Images/${seg(imageType)}/$imageIndex';
    await _http.request<void>(path, method: 'DELETE');
  }

  /// `POST /Items/{itemId}/Images/{imageType}/{imageIndex}/Index` —
  /// reorder a Backdrop or Screenshot image's index.
  Future<void> reorderItemImage({
    required String itemId,
    required String imageType,
    required int imageIndex,
    required int newIndex,
  }) async {
    await _http.request<void>(
      '/Items/${seg(itemId)}/Images/${seg(imageType)}/$imageIndex/Index',
      method: 'POST',
      queryParameters: {'newIndex': newIndex},
    );
  }

  // ---------------------------------------------------------------------------
  // Splashscreen (server branding)
  // ---------------------------------------------------------------------------

  /// `GET /Branding/Splashscreen` — URL for the server's splash
  /// screen image (login page background).
  ///
  /// This operation does not resize: the only supported query params are
  /// `tag` (cache-busting hash) and `format` — one of the
  /// [formatBmp]/[formatGif]/[formatJpg]/[formatPng]/[formatWebp]/[formatSvg]
  /// constants.
  String splashscreenUrl({String? tag, String? format}) {
    return _http.url('/Branding/Splashscreen', {
      'tag': ?tag,
      'format': ?format,
    });
  }

  /// `POST /Branding/Splashscreen` — upload a custom splash screen.
  /// Admin-only. [body] is the raw image bytes, base64-encoded on the
  /// wire (the endpoint reads the body as base64 text, not raw binary).
  Future<void> uploadSplashscreen({
    required Uint8List body,
    String contentType = 'image/jpeg',
  }) async {
    await _http.request<void>(
      '/Branding/Splashscreen',
      method: 'POST',
      data: base64.encode(body),
      extraHeaders: {'Content-Type': contentType},
    );
  }

  /// `DELETE /Branding/Splashscreen` — remove the custom splash
  /// screen and revert to the default. Admin-only.
  Future<void> deleteSplashscreen() async {
    await _http.request<void>('/Branding/Splashscreen', method: 'DELETE');
  }

  // ---------------------------------------------------------------------------
  // Internal helpers
  // ---------------------------------------------------------------------------

  String _entityImageUrl(
    String entityPath,
    String name,
    String type,
    int? imageIndex, {
    String? tag,
    int? maxWidth,
    int? maxHeight,
    int? width,
    int? height,
    int? fillWidth,
    int? fillHeight,
    int? quality,
    String? format,
    double? percentPlayed,
    int? unplayedCount,
    int? blur,
    String? backgroundColor,
    double? foregroundLayer,
  }) {
    final qp = _sizing(
      tag: tag,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      width: width,
      height: height,
      fillWidth: fillWidth,
      fillHeight: fillHeight,
      quality: quality,
      format: format,
      percentPlayed: percentPlayed,
      unplayedCount: unplayedCount,
      blur: blur,
      backgroundColor: backgroundColor,
      foregroundLayer: foregroundLayer,
    );
    final indexPart = imageIndex == null ? '' : '/$imageIndex';
    return _http.url(
      '/$entityPath/${Uri.encodeComponent(name)}/Images/$type$indexPart',
      qp,
    );
  }
}
