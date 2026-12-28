// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// Stand-ins for the names of the app the snippets of the pages use,
/// for `test/doc_snippets_test.dart`. Never run.
library;

import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:http/http.dart' as http;

late JellyfinClient jellyfin;
late JellyfinCredentials credentials;
late http.Client myHttpClient;

late JellyfinItem item, track, album, artist, playlist, genre;
late JellyfinItem movie, film, series, episode, channel, programme;
late JellyfinItem firstTrack, secondTrack, firstAlbum, secondAlbum, thirdAlbum;
late List<JellyfinItem> albums, tracks, edited, visibleChannels;
late JellyfinItem music, movies;
late JellyfinSession session, target;
late JellyfinUser friend;
late JellyfinLyrics lyrics;
late JellyfinMediaSource source;
late JellyfinMediaStream stream;
late JellyfinDeviceProfile myProfile;
late JellyfinCancelToken token;

late String username, password, code, deviceId, savedToken, savedUserId;
late String address, url, imageUrl, coverId, path, query, newOverview;
late String itemId, albumId, musicLibraryId, sessionId, playSessionId;
late String? liveStreamId;
late int oldIndex;
late Duration position;
late DateTime playedAt;
late Directory folder;
late List<String> savedIds;
late List<int> certificate;

enum Quality { original, reduced }

class Uuid {
  const Uuid();
  String v4() => '';
}

/// The app's own objects and functions, of any type.
late dynamic analyser,
    database,
    handleEvent,
    launchUrl,
    loadCurrent,
    log,
    play,
    playItems,
    playQueue,
    player,
    addChip,
    refresh,
    refreshScreen,
    reloadLibrary,
    reloadSoon,
    schedule,
    show,
    showAlbums,
    showCode,
    showError,
    showHome,
    showMessage,
    showOffline,
    showPlaying,
    showProgress,
    showResults,
    showRow,
    showSignIn,
    showSyncedLyrics,
    showText,
    showThumbnail,
    signInAgain,
    tryLater,
    updateHeart;
typedef MyPlayer = dynamic;
