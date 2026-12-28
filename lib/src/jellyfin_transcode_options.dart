// Copyright © 2026 & onwards, Alessandro Di Ronza <ales.drnz@gmail.com>.
// All rights reserved.
// Use of this source code is governed by BSD 3-Clause license that can be found in the LICENSE file.

/// @docImport 'api/jellyfin_audio_api.dart';
/// @docImport 'api/jellyfin_hls_api.dart';
/// @docImport 'api/jellyfin_videos_api.dart';
library;

/// The finer settings of a conversion, for the methods that build a stream
/// URL: [JellyfinVideosApi.streamUrl], [JellyfinAudioApi.transcodedStreamUrl]
/// and the playlists of [JellyfinHlsApi].
///
/// ```dart
/// final url = jf.hls.videoMasterUrl(
///   itemId: film.id,
///   videoCodec: 'h264',
///   audioCodec: 'aac',
///   videoBitRate: 4000000,
///   options: const JellyfinTranscodeOptions(
///     profile: 'high',
///     level: '41',
///     audioChannels: 2,
///     segmentLength: 6,
///   ),
/// );
/// ```
///
/// A field left `null` leaves the choice to the server. A parameter of the
/// method wins over the field of the same name here, and `params` over both.
///
/// A field that means nothing to a route is not sent to it. An audio route
/// takes [audioChannels], [transcodingMaxAudioChannels], [audioSampleRate],
/// [enableAudioVbrEncoding], [cpuCoreLimit], [liveStreamId],
/// [transcodeReasons] and, for HLS, the three `segment` fields. Each field
/// was seen to change the command Jellyfin 12.4 gives FFmpeg.
///
/// For the real conversion of a film let the server decide with
/// `mediaInfo.postedInfo` and play the `transcodingUrl` it answers.
///
/// {@category Video and subtitles}
final class JellyfinTranscodeOptions {
  /// `false` converts the picture even when the player could take it as it
  /// is.
  final bool? allowVideoStreamCopy;

  /// `false` converts the sound even when the player could take it as it is.
  final bool? allowAudioStreamCopy;

  /// `false` stops the server from copying a stream only because it already
  /// matches what was asked for. [allowVideoStreamCopy] and
  /// [allowAudioStreamCopy] are the sure way to a conversion.
  final bool? enableAutoStreamCopy;

  /// The video stream to play, by its index in the source, for a file that
  /// has more than one.
  final int? videoStreamIndex;

  /// The exact frame rate to convert to.
  final double? framerate;

  /// The greatest frame rate to convert to.
  final double? maxFramerate;

  /// The codec profile, such as `high` or `baseline`.
  final String? profile;

  /// The codec level, such as `41` for H.264 4.1.
  final String? level;

  /// The greatest bit depth of the picture: `8` makes a 10-bit film play on
  /// older devices.
  final int? maxVideoBitDepth;

  /// The most reference frames the player takes. A source with more is
  /// converted.
  final int? maxRefFrames;

  /// `true` converts H.264 that is not stored in the AVC form, as in a
  /// transport stream.
  final bool? requireAvc;

  /// `true` converts a picture whose pixels are not square.
  final bool? requireNonAnamorphic;

  /// `true` removes interlacing while it converts.
  final bool? deinterlace;

  /// How many channels the sound is converted to.
  final int? audioChannels;

  /// The most channels a conversion may have. Sound that is copied keeps its
  /// own.
  final int? transcodingMaxAudioChannels;

  /// The sample rate of the sound, in hertz.
  final int? audioSampleRate;

  /// The greatest bit depth of the sound.
  final int? maxAudioBitDepth;

  /// `false` asks for a constant audio bitrate. It matters only when the
  /// administrator has turned variable bitrate on.
  final bool? enableAudioVbrEncoding;

  /// The codec for the subtitles that travel inside the stream.
  final String? subtitleCodec;

  /// `true` draws the selected subtitles on the picture whenever it is
  /// converted. HLS only: elsewhere ask for the `Encode` subtitle method.
  final bool? alwaysBurnInSubtitleWhenTranscoding;

  /// `true` keeps the timestamps of the file in a progressive stream that
  /// starts further on. HLS always keeps them.
  final bool? copyTimestamps;

  /// `true` writes a transport stream in the M2TS form some televisions
  /// want. Progressive streams only.
  final bool? enableMpegtsM2TsMode;

  /// How many processor threads the conversion may use.
  final int? cpuCoreLimit;

  /// The live stream to read, as `mediaInfo.openLiveStream` answered it. The
  /// server answers `404` for one it does not have open.
  final String? liveStreamId;

  /// Why the player needs a conversion, such as `VideoCodecNotSupported`. The
  /// administrator sees it on the session.
  final List<String> transcodeReasons;

  /// The format of the HLS segments: `ts` or `mp4`.
  final String? segmentContainer;

  /// How long each HLS segment is, in seconds.
  final int? segmentLength;

  /// How many segments a live playlist waits for before the server answers.
  final int? minSegments;

  /// Settings to add to a conversion; every one is optional.
  const JellyfinTranscodeOptions({
    this.allowVideoStreamCopy,
    this.allowAudioStreamCopy,
    this.enableAutoStreamCopy,
    this.videoStreamIndex,
    this.framerate,
    this.maxFramerate,
    this.profile,
    this.level,
    this.maxVideoBitDepth,
    this.maxRefFrames,
    this.requireAvc,
    this.requireNonAnamorphic,
    this.deinterlace,
    this.audioChannels,
    this.transcodingMaxAudioChannels,
    this.audioSampleRate,
    this.maxAudioBitDepth,
    this.enableAudioVbrEncoding,
    this.subtitleCodec,
    this.alwaysBurnInSubtitleWhenTranscoding,
    this.copyTimestamps,
    this.enableMpegtsM2TsMode,
    this.cpuCoreLimit,
    this.liveStreamId,
    this.transcodeReasons = const [],
    this.segmentContainer,
    this.segmentLength,
    this.minSegments,
  });
}

/// What [JellyfinTranscodeOptions] sends to each kind of route. Not
/// exported.
extension JellyfinTranscodeOptionsQuery on JellyfinTranscodeOptions {
  /// For `/Videos/{id}/stream`.
  Map<String, Object?> get videoProgressive => {
    ..._video,
    'CopyTimestamps': copyTimestamps,
    'EnableMpegtsM2TsMode': enableMpegtsM2TsMode,
  };

  /// For the HLS playlists of a video.
  Map<String, Object?> get videoHls => {
    ..._video,
    ..._segments,
    'AlwaysBurnInSubtitleWhenTranscoding': alwaysBurnInSubtitleWhenTranscoding,
  };

  /// For `/Videos/{id}/live.m3u8`.
  Map<String, Object?> get videoLive => {
    ...videoHls,
    'MinSegments': minSegments,
  };

  /// For `/Audio/{id}/stream.{container}`.
  Map<String, Object?> get audioProgressive => {
    'AudioChannels': audioChannels,
    'TranscodingMaxAudioChannels': transcodingMaxAudioChannels,
    'AudioSampleRate': audioSampleRate,
    'EnableAudioVbrEncoding': enableAudioVbrEncoding,
    'CpuCoreLimit': cpuCoreLimit,
    'LiveStreamId': liveStreamId,
    if (transcodeReasons.isNotEmpty)
      'TranscodeReasons': transcodeReasons.join(','),
  };

  /// For the HLS playlists of an audio item.
  Map<String, Object?> get audioHls => {
    ...audioProgressive,
    ..._segments,
    'MinSegments': minSegments,
  };

  Map<String, Object?> get _segments => {
    'SegmentContainer': segmentContainer,
    'SegmentLength': segmentLength,
  };

  Map<String, Object?> get _video => {
    ...audioProgressive,
    'AllowVideoStreamCopy': allowVideoStreamCopy,
    'AllowAudioStreamCopy': allowAudioStreamCopy,
    'EnableAutoStreamCopy': enableAutoStreamCopy,
    'VideoStreamIndex': videoStreamIndex,
    'Framerate': framerate,
    'MaxFramerate': maxFramerate,
    'Profile': profile,
    'Level': level,
    'MaxVideoBitDepth': maxVideoBitDepth,
    'MaxRefFrames': maxRefFrames,
    'RequireAvc': requireAvc,
    'RequireNonAnamorphic': requireNonAnamorphic,
    'DeInterlace': deinterlace,
    'MaxAudioBitDepth': maxAudioBitDepth,
    'SubtitleCodec': subtitleCodec,
  };
}
