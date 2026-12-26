import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../l10n/l10n.dart';
import '../api/subsonic_models.dart';

/// User-selected streaming quality preset.
enum AudioQualityPreset {
  max(
    id: 'max',
    label: 'Max (Original)',
    subtitle: 'Stream original lossless or source file directly',
    maxBitRate: null,
    format: 'raw',
  ),
  mp3_320(
    id: 'mp3_320',
    label: 'High · 320 MP3',
    subtitle: '320 kbps MP3 transcode for broad compatibility',
    maxBitRate: 320,
    format: 'mp3',
  ),
  opus192(
    id: 'opus_192',
    label: 'Balanced · 192 OPUS',
    subtitle: '192 kbps Opus — high efficiency over bandwidth',
    maxBitRate: 192,
    format: 'opus',
  ),
  mp3_192(
    id: 'mp3_192',
    label: 'Data Saver · 192 MP3',
    subtitle: '192 kbps MP3 for slower connections',
    maxBitRate: 192,
    format: 'mp3',
  );

  const AudioQualityPreset({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.maxBitRate,
    required this.format,
  });

  final String id;
  final String label;
  final String subtitle;
  final int? maxBitRate;
  final String format;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    AudioQualityPreset.max => l10n.miscQualityMaxLabel,
    AudioQualityPreset.mp3_320 => l10n.miscQualityHighMp3Label,
    AudioQualityPreset.opus192 => l10n.miscQualityBalancedOpusLabel,
    AudioQualityPreset.mp3_192 => l10n.miscQualityDataSaverMp3Label,
  };

  String localizedSubtitle(AppLocalizations l10n) => switch (this) {
    AudioQualityPreset.max => l10n.miscQualityMaxSubtitle,
    AudioQualityPreset.mp3_320 => l10n.miscQualityHighMp3Subtitle,
    AudioQualityPreset.opus192 => l10n.miscQualityBalancedOpusSubtitle,
    AudioQualityPreset.mp3_192 => l10n.miscQualityDataSaverMp3Subtitle,
  };

  static AudioQualityPreset fromId(String? id) {
    if (id == 'aac_256') return AudioQualityPreset.mp3_320;
    for (final preset in values) {
      if (preset.id == id) return preset;
    }
    return AudioQualityPreset.max;
  }
}

/// User-selected format preset for local offline downloads.
enum DownloadFormatPreset {
  sameAsStreaming(
    id: 'same_as_streaming',
    label: 'Same as streaming quality',
    subtitle: 'Follow your active streaming quality setting',
    format: null,
    maxBitRate: null,
  ),
  original(
    id: 'original',
    label: 'Original (Lossless / Source)',
    subtitle: 'Save the original source file without transcoding',
    format: 'raw',
    maxBitRate: null,
  ),
  flac(
    id: 'flac',
    label: 'FLAC · Lossless',
    subtitle: 'Lossless FLAC transcode',
    format: 'flac',
    maxBitRate: null,
  ),
  opus256(
    id: 'opus_256',
    label: 'OPUS · 256 kbps',
    subtitle: 'Near-transparent 256 kbps Opus',
    format: 'opus',
    maxBitRate: 256,
  ),
  opus192(
    id: 'opus_192',
    label: 'OPUS · 192 kbps',
    subtitle: 'High-efficiency 192 kbps Opus',
    format: 'opus',
    maxBitRate: 192,
  ),
  opus128(
    id: 'opus_128',
    label: 'OPUS · 128 kbps',
    subtitle: 'Compact 128 kbps Opus for smaller offline storage',
    format: 'opus',
    maxBitRate: 128,
  ),
  aac256(
    id: 'aac_256',
    label: 'AAC · 256 kbps',
    subtitle: '256 kbps AAC (.m4a)',
    format: 'aac',
    maxBitRate: 256,
  ),
  aac192(
    id: 'aac_192',
    label: 'AAC · 192 kbps',
    subtitle: '192 kbps AAC (.m4a)',
    format: 'aac',
    maxBitRate: 192,
  ),
  mp3_320(
    id: 'mp3_320',
    label: 'MP3 · 320 kbps',
    subtitle: '320 kbps MP3 for maximum compatibility',
    format: 'mp3',
    maxBitRate: 320,
  ),
  mp3_192(
    id: 'mp3_192',
    label: 'MP3 · 192 kbps',
    subtitle: '192 kbps MP3',
    format: 'mp3',
    maxBitRate: 192,
  ),
  mp3_128(
    id: 'mp3_128',
    label: 'MP3 · 128 kbps',
    subtitle: '128 kbps MP3 for smaller downloads',
    format: 'mp3',
    maxBitRate: 128,
  );

  const DownloadFormatPreset({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.format,
    required this.maxBitRate,
  });

  final String id;
  final String label;
  final String subtitle;
  final String? format;
  final int? maxBitRate;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    DownloadFormatPreset.sameAsStreaming =>
      l10n.miscDownloadFormatSameAsStreaming,
    DownloadFormatPreset.original => l10n.miscDownloadFormatOriginal,
    DownloadFormatPreset.flac => l10n.miscDownloadFormatFlac,
    DownloadFormatPreset.opus256 => l10n.miscDownloadFormatOpus256,
    DownloadFormatPreset.opus192 => l10n.miscDownloadFormatOpus192,
    DownloadFormatPreset.opus128 => l10n.miscDownloadFormatOpus128,
    DownloadFormatPreset.aac256 => l10n.miscDownloadFormatAac256,
    DownloadFormatPreset.aac192 => l10n.miscDownloadFormatAac192,
    DownloadFormatPreset.mp3_320 => l10n.miscDownloadFormatMp3Kbps320,
    DownloadFormatPreset.mp3_192 => l10n.miscDownloadFormatMp3Kbps192,
    DownloadFormatPreset.mp3_128 => l10n.miscDownloadFormatMp3Kbps128,
  };

  String localizedSubtitle(AppLocalizations l10n) => switch (this) {
    DownloadFormatPreset.sameAsStreaming =>
      l10n.miscDownloadFormatSameAsStreamingSubtitle,
    DownloadFormatPreset.original => l10n.miscDownloadFormatOriginalSubtitle,
    DownloadFormatPreset.flac => l10n.miscDownloadFormatFlacSubtitle,
    DownloadFormatPreset.opus256 => l10n.miscDownloadFormatOpus256Subtitle,
    DownloadFormatPreset.opus192 => l10n.miscDownloadFormatOpus192Subtitle,
    DownloadFormatPreset.opus128 => l10n.miscDownloadFormatOpus128Subtitle,
    DownloadFormatPreset.aac256 => l10n.miscDownloadFormatAac256Subtitle,
    DownloadFormatPreset.aac192 => l10n.miscDownloadFormatAac192Subtitle,
    DownloadFormatPreset.mp3_320 => l10n.miscDownloadFormatMp3Kbps320Subtitle,
    DownloadFormatPreset.mp3_192 => l10n.miscDownloadFormatMp3Kbps192Subtitle,
    DownloadFormatPreset.mp3_128 => l10n.miscDownloadFormatMp3Kbps128Subtitle,
  };

  /// Converts a non-original transcode preset to a [TranscodeProfileSelection]
  /// so [DownloadManager] encodes and requests the exact format + bitrate.
  /// Returns `null` for [sameAsStreaming] and [original].
  TranscodeProfileSelection? toTranscodeProfile() {
    final fmt = format;
    if (fmt == null || fmt == 'raw') return null;
    return TranscodeProfileSelection(
      id: 'download_$id',
      format: fmt,
      bitRate: maxBitRate ?? 0,
    );
  }

  static DownloadFormatPreset fromId(String? id) {
    for (final preset in values) {
      if (preset.id == id) return preset;
    }
    return DownloadFormatPreset.sameAsStreaming;
  }
}

/// User-selected Onzoku server transcode profile.
@immutable
class TranscodeProfileSelection {
  const TranscodeProfileSelection({
    required this.id,
    required this.format,
    required this.bitRate,
  });

  final String id;
  final String format;
  final int bitRate;

  String get label => bitRate > 0
      ? '${format.toUpperCase()} · $bitRate kbps'
      : '${format.toUpperCase()} · Lossless';

  String get subtitle => bitRate > 0
      ? 'Server transcode profile ($bitRate kbps ${format.toUpperCase()})'
      : 'Server transcode profile (${format.toUpperCase()})';

  String localizedLabel(AppLocalizations l10n) => bitRate > 0
      ? l10n.miscTranscodeProfileLabelBitrate(format.toUpperCase(), bitRate)
      : l10n.miscTranscodeProfileLabelLossless(format.toUpperCase());

  String localizedSubtitle(AppLocalizations l10n) => bitRate > 0
      ? l10n.miscTranscodeProfileSubtitleBitrate(bitRate, format.toUpperCase())
      : l10n.miscTranscodeProfileSubtitleLossless(format.toUpperCase());

  String encode() => '$id|$format|$bitRate';

  static TranscodeProfileSelection? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final parts = raw.split('|');
    if (parts.length != 3) return null;
    final id = parts[0].trim();
    final format = parts[1].trim();
    final bitRate = int.tryParse(parts[2].trim());
    if (id.isEmpty || format.isEmpty || bitRate == null || bitRate < 0) {
      return null;
    }
    return TranscodeProfileSelection(
      id: id,
      format: format,
      bitRate: bitRate,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TranscodeProfileSelection &&
      other.id == id &&
      other.format == format &&
      other.bitRate == bitRate;

  @override
  int get hashCode => Object.hash(id, format, bitRate);
}

/// ReplayGain normalization mode.
enum ReplayGainMode {
  off(id: 'off', label: 'Off'),
  track(id: 'track', label: 'Track'),
  album(id: 'album', label: 'Album'),
  auto(id: 'auto', label: 'Auto');

  const ReplayGainMode({required this.id, required this.label});

  final String id;
  final String label;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    ReplayGainMode.off => l10n.ambienceOff,
    ReplayGainMode.track => l10n.tagEditorTrack,
    ReplayGainMode.album => l10n.librarySortAlbum,
    ReplayGainMode.auto => l10n.commonAuto,
  };

  static ReplayGainMode fromId(String? id) {
    for (final mode in values) {
      if (mode.id == id) return mode;
    }
    return ReplayGainMode.auto;
  }
}

/// Allowed ReplayGain pre-amp adjustment range in dB.
const double kReplayGainMinPreAmpDb = -12.0;
const double kReplayGainMaxPreAmpDb = 12.0;

/// Allowed fallback ReplayGain pre-amp adjustment range in dB for tracks
/// without any ReplayGain tags.
const double kReplayGainMinFallbackPreAmpDb = -12.0;
const double kReplayGainMaxFallbackPreAmpDb = 12.0;

/// Default fallback ReplayGain pre-amp in dB applied to untagged tracks when
/// ReplayGain is enabled so they don't blast louder than tagged tracks.
const double kReplayGainDefaultFallbackPreAmpDb = -4.0;

/// Computes the effective ReplayGain adjustment in dB from [info].
///
/// - [ReplayGainMode.off]: always returns `0.0`.
/// - [ReplayGainMode.track]: prefers track gain/peak, falling back to album.
/// - [ReplayGainMode.album]: prefers album gain/peak, falling back to track.
/// - [ReplayGainMode.auto]: uses album gain/peak when [preferAlbum] is true,
///   otherwise track gain/peak.
///
/// When [info] is null or has no finite track/album gain tags, applies
/// [fallbackPreAmpDb] (clamped to `[kReplayGainMinFallbackPreAmpDb,
/// kReplayGainMaxFallbackPreAmpDb]` and `[minDb, maxDb]`).
///
/// Otherwise applies [preAmpDb], enforces an anti-clipping peak guard
/// (`<= 20 * log10(1.0 / peak)`), and clamps the result to `[minDb, maxDb]`.
double computeReplayGainDb(
  ReplayGainInfo? info,
  ReplayGainMode mode, {
  bool preferAlbum = false,
  double preAmpDb = 0.0,
  double fallbackPreAmpDb = 0.0,
  double minDb = -30.0,
  double maxDb = 12.0,
}) {
  if (mode == ReplayGainMode.off) return 0.0;

  final useAlbum =
      mode == ReplayGainMode.album ||
      (mode == ReplayGainMode.auto && preferAlbum);

  final double? gainDb;
  final double? peak;
  if (info == null) {
    gainDb = null;
    peak = null;
  } else if (useAlbum) {
    gainDb = info.albumGain ?? info.trackGain;
    peak = info.albumGain != null
        ? (info.albumPeak ?? info.trackPeak)
        : (info.trackPeak ?? info.albumPeak);
  } else {
    gainDb = info.trackGain ?? info.albumGain;
    peak = info.trackGain != null
        ? (info.trackPeak ?? info.albumPeak)
        : (info.albumPeak ?? info.trackPeak);
  }

  if (gainDb == null || !gainDb.isFinite) {
    if (!fallbackPreAmpDb.isFinite || fallbackPreAmpDb == 0.0) return 0.0;
    final clampedFallback = fallbackPreAmpDb.clamp(
      kReplayGainMinFallbackPreAmpDb,
      kReplayGainMaxFallbackPreAmpDb,
    );
    return clampedFallback.clamp(minDb, maxDb);
  }

  final effectivePreAmp = preAmpDb.isFinite
      ? preAmpDb.clamp(kReplayGainMinPreAmpDb, kReplayGainMaxPreAmpDb)
      : 0.0;
  var effectiveDb = gainDb + effectivePreAmp;
  if (!effectiveDb.isFinite) return 0.0;

  if (peak != null && peak.isFinite && peak > 0.0) {
    final maxNoClipDb = 20.0 * math.log(1.0 / peak) / math.ln10;
    if (maxNoClipDb.isFinite && effectiveDb > maxNoClipDb) {
      effectiveDb = maxNoClipDb;
    }
  }

  return effectiveDb.clamp(minDb, maxDb);
}

/// Computes a linear volume multiplier from ReplayGain metadata.
///
/// - [ReplayGainMode.off]: always returns `1.0`.
/// - [ReplayGainMode.track]: prefers track gain/peak, falling back to album.
/// - [ReplayGainMode.album]: prefers album gain/peak, falling back to track.
/// - [ReplayGainMode.auto]: uses album gain/peak when [preferAlbum] is true,
///   otherwise track gain/peak.
///
/// When [info] is null or has no finite track/album gain tags, applies
/// [fallbackPreAmpDb] (clamped to `[kReplayGainMinFallbackPreAmpDb,
/// kReplayGainMaxFallbackPreAmpDb]`).
///
/// Otherwise applies [preAmpDb], enforces an anti-clipping peak guard
/// (`<= 1.0 / peak`), and clamps the final multiplier to `[0.0, maxScale]`.
double computeReplayGainScale(
  ReplayGainInfo? info,
  ReplayGainMode mode, {
  bool preferAlbum = false,
  double preAmpDb = 0.0,
  double fallbackPreAmpDb = 0.0,
  double maxScale = 1.0,
}) {
  if (mode == ReplayGainMode.off) return 1.0;

  final useAlbum =
      mode == ReplayGainMode.album ||
      (mode == ReplayGainMode.auto && preferAlbum);

  final double? gainDb;
  final double? peak;
  if (info == null) {
    gainDb = null;
    peak = null;
  } else if (useAlbum) {
    gainDb = info.albumGain ?? info.trackGain;
    peak = info.albumGain != null
        ? (info.albumPeak ?? info.trackPeak)
        : (info.trackPeak ?? info.albumPeak);
  } else {
    gainDb = info.trackGain ?? info.albumGain;
    peak = info.trackGain != null
        ? (info.trackPeak ?? info.albumPeak)
        : (info.albumPeak ?? info.trackPeak);
  }

  final upper = maxScale.isFinite && maxScale > 0.0 ? maxScale : 1.0;

  if (gainDb == null || !gainDb.isFinite) {
    if (!fallbackPreAmpDb.isFinite || fallbackPreAmpDb == 0.0) return 1.0;
    final clampedFallback = fallbackPreAmpDb.clamp(
      kReplayGainMinFallbackPreAmpDb,
      kReplayGainMaxFallbackPreAmpDb,
    );
    final fallbackScale = math.pow(10.0, clampedFallback / 20.0).toDouble();
    if (!fallbackScale.isFinite || fallbackScale < 0.0) return 1.0;
    return fallbackScale.clamp(0.0, upper);
  }

  final effectivePreAmp = preAmpDb.isFinite
      ? preAmpDb.clamp(kReplayGainMinPreAmpDb, kReplayGainMaxPreAmpDb)
      : 0.0;
  final effectiveDb = gainDb + effectivePreAmp;
  var scale = math.pow(10.0, effectiveDb / 20.0).toDouble();
  if (!scale.isFinite || scale < 0.0) return 1.0;

  if (peak != null && peak.isFinite && peak > 0.0) {
    final maxNoClip = 1.0 / peak;
    if (scale > maxNoClip) {
      scale = maxNoClip;
    }
  }

  return scale.clamp(0.0, upper);
}

/// Audio source type used to compute the quality chip label.
enum PlaybackSource { stream, download }

/// Effective network condition driving adaptive quality and offline rules.
enum NetworkCondition {
  wifi('wifi', 'Wi-Fi / Ethernet'),
  cellular('cellular', 'Mobile Data'),
  offline('offline', 'Offline');

  const NetworkCondition(this.id, this.label);
  final String id;
  final String label;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    NetworkCondition.wifi => l10n.miscNetworkWifiEthernet,
    NetworkCondition.cellular => l10n.miscNetworkMobileData,
    NetworkCondition.offline => l10n.commonOffline,
  };

  bool get isOffline => this == NetworkCondition.offline;

  static NetworkCondition fromId(String? id) => values.firstWhere(
    (e) => e.id == id,
    orElse: () => NetworkCondition.wifi,
  );
}

const Set<String> _losslessFormats = {
  'raw',
  'flac',
  'alac',
  'wav',
  'aiff',
  'aif',
  'dsd',
  'dsf',
  'dff',
  'ape',
  'wv',
  'pcm',
};

String formatQualityChip({
  required PlaybackSource source,
  required String effectiveFormat,
  required int effectiveBitrate,
}) {
  if (source == PlaybackSource.download) {
    return 'DOWNLOADED';
  }
  final fmt = effectiveFormat.trim().toLowerCase();
  if (fmt.isEmpty && effectiveBitrate <= 0) {
    return 'MAX';
  }
  if (_losslessFormats.contains(fmt)) {
    return 'MAX';
  }
  final upper = fmt.toUpperCase();
  if (effectiveBitrate > 0 && upper.isNotEmpty) {
    return '$effectiveBitrate $upper';
  }
  if (upper.isNotEmpty) {
    return upper;
  }
  return 'MAX';
}

@immutable
class ResolvedQuality {
  const ResolvedQuality({
    required this.source,
    required this.effectiveFormat,
    required this.effectiveBitrate,
    required this.requestFormat,
    required this.requestMaxBitRate,
  });

  final PlaybackSource source;
  final String effectiveFormat;
  final int effectiveBitrate;
  final String? requestFormat;
  final int? requestMaxBitRate;

  String get chipLabel => formatQualityChip(
    source: source,
    effectiveFormat: effectiveFormat,
    effectiveBitrate: effectiveBitrate,
  );

  @override
  bool operator ==(Object other) =>
      other is ResolvedQuality &&
      other.source == source &&
      other.effectiveFormat == effectiveFormat &&
      other.effectiveBitrate == effectiveBitrate &&
      other.requestFormat == requestFormat &&
      other.requestMaxBitRate == requestMaxBitRate;

  @override
  int get hashCode => Object.hash(
    source,
    effectiveFormat,
    effectiveBitrate,
    requestFormat,
    requestMaxBitRate,
  );
}

ResolvedQuality _resolveServerProfile(TranscodeProfileSelection profile) {
  return ResolvedQuality(
    source: PlaybackSource.stream,
    effectiveFormat: profile.format,
    effectiveBitrate: profile.bitRate,
    requestFormat: profile.format,
    requestMaxBitRate: profile.bitRate > 0 ? profile.bitRate : null,
  );
}

/// Resolves effective stream parameters and chip label for [track] under [preset].
ResolvedQuality resolveEffectiveQuality(
  AudioQualityPreset preset,
  Track track, {
  AudioQualityPreset? mobilePreset,
  TranscodeProfileSelection? serverProfile,
  TranscodeProfileSelection? mobileServerProfile,
  bool isDownloaded = false,
  bool adaptiveQuality = false,
  NetworkCondition network = NetworkCondition.wifi,
}) {
  if (isDownloaded) {
    return ResolvedQuality(
      source: PlaybackSource.download,
      effectiveFormat: track.suffix.isNotEmpty ? track.suffix : 'raw',
      effectiveBitrate: track.bitRate,
      requestFormat: null,
      requestMaxBitRate: null,
    );
  }
  var effectivePreset = preset;
  if (adaptiveQuality && network == NetworkCondition.cellular) {
    if (mobileServerProfile != null) {
      return _resolveServerProfile(mobileServerProfile);
    }
    if (mobilePreset != null) {
      effectivePreset = mobilePreset;
    } else if (serverProfile != null) {
      if (serverProfile.bitRate > 192 || serverProfile.bitRate == 0) {
        effectivePreset = AudioQualityPreset.opus192;
      } else {
        return _resolveServerProfile(serverProfile);
      }
    } else {
      effectivePreset =
          (preset == AudioQualityPreset.max ||
                  (preset.maxBitRate != null && preset.maxBitRate! > 192))
              ? AudioQualityPreset.opus192
              : preset;
    }
  } else if (serverProfile != null) {
    return _resolveServerProfile(serverProfile);
  }
  if (effectivePreset == AudioQualityPreset.max) {
    final trackFmt = track.suffix.trim().toLowerCase();
    final effectiveFmt =
        trackFmt.isEmpty || _losslessFormats.contains(trackFmt) ? 'raw' : trackFmt;
    return ResolvedQuality(
      source: PlaybackSource.stream,
      effectiveFormat: effectiveFmt,
      effectiveBitrate: track.bitRate,
      requestFormat: null,
      requestMaxBitRate: null,
    );
  }
  return ResolvedQuality(
    source: PlaybackSource.stream,
    effectiveFormat: effectivePreset.format,
    effectiveBitrate: effectivePreset.maxBitRate ?? 0,
    requestFormat: effectivePreset.format,
    requestMaxBitRate: effectivePreset.maxBitRate,
  );
}
