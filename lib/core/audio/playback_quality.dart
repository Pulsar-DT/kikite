import 'package:flutter/foundation.dart';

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

  static AudioQualityPreset fromId(String? id) {
    if (id == 'aac_256') return AudioQualityPreset.mp3_320;
    for (final preset in values) {
      if (preset.id == id) return preset;
    }
    return AudioQualityPreset.max;
  }
}

/// ReplayGain normalization mode.
enum ReplayGainMode {
  off(id: 'off', label: 'Off'),
  auto(id: 'auto', label: 'Auto');

  const ReplayGainMode({required this.id, required this.label});

  final String id;
  final String label;

  static ReplayGainMode fromId(String? id) {
    for (final mode in values) {
      if (mode.id == id) return mode;
    }
    return ReplayGainMode.auto;
  }
}

/// Audio source type used to compute the quality chip label.
enum PlaybackSource { stream, download }

/// Effective network condition driving adaptive quality rules.
enum NetworkCondition {
  wifi('wifi', 'Wi-Fi / Ethernet'),
  cellular('cellular', 'Mobile Data');

  const NetworkCondition(this.id, this.label);
  final String id;
  final String label;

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

/// Resolves effective stream parameters and chip label for [track] under [preset].
ResolvedQuality resolveEffectiveQuality(
  AudioQualityPreset preset,
  Track track, {
  AudioQualityPreset? mobilePreset,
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
    effectivePreset = mobilePreset ??
        ((preset == AudioQualityPreset.max ||
                (preset.maxBitRate != null && preset.maxBitRate! > 192))
            ? AudioQualityPreset.opus192
            : preset);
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
