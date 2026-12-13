import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_quality.dart';

void main() {
  const flacTrack = Track(
    id: 't1',
    title: 'Sample FLAC',
    suffix: 'flac',
    bitRate: 1024,
  );

  group('TranscodeProfileSelection', () {
    test('label and subtitle format lossy and lossless profiles', () {
      const lossy = TranscodeProfileSelection(
        id: 'p-opus-160',
        format: 'opus',
        bitRate: 160,
      );
      expect(lossy.label, 'OPUS · 160 kbps');
      expect(lossy.subtitle, 'Server transcode profile (160 kbps OPUS)');

      const lossless = TranscodeProfileSelection(
        id: 'p-flac-0',
        format: 'flac',
        bitRate: 0,
      );
      expect(lossless.label, 'FLAC · Lossless');
      expect(lossless.subtitle, 'Server transcode profile (FLAC)');
    });

    test('encode and tryDecode round-trip and reject invalid payloads', () {
      const original = TranscodeProfileSelection(
        id: 'prof-1',
        format: 'aac',
        bitRate: 256,
      );
      final encoded = original.encode();
      expect(encoded, 'prof-1|aac|256');
      final decoded = TranscodeProfileSelection.tryDecode(encoded);
      expect(decoded, original);
      expect(decoded.hashCode, original.hashCode);

      const lossless = TranscodeProfileSelection(
        id: 'prof-flac',
        format: 'flac',
        bitRate: 0,
      );
      expect(
        TranscodeProfileSelection.tryDecode(lossless.encode()),
        lossless,
      );

      expect(TranscodeProfileSelection.tryDecode(null), isNull);
      expect(TranscodeProfileSelection.tryDecode(''), isNull);
      expect(TranscodeProfileSelection.tryDecode('max'), isNull);
      expect(TranscodeProfileSelection.tryDecode('a|b'), isNull);
      expect(TranscodeProfileSelection.tryDecode('a|b|128|extra'), isNull);
      expect(TranscodeProfileSelection.tryDecode('|mp3|320'), isNull);
      expect(TranscodeProfileSelection.tryDecode('id||320'), isNull);
      expect(TranscodeProfileSelection.tryDecode('id|mp3|-1'), isNull);
      expect(TranscodeProfileSelection.tryDecode('id|mp3|abc'), isNull);
    });
  });

  group('resolveEffectiveQuality with Onzoku server profiles', () {
    const serverOpus256 = TranscodeProfileSelection(
      id: 'p1',
      format: 'opus',
      bitRate: 256,
    );
    const serverOpus128 = TranscodeProfileSelection(
      id: 'p2',
      format: 'opus',
      bitRate: 128,
    );
    const serverFlac = TranscodeProfileSelection(
      id: 'p3',
      format: 'flac',
      bitRate: 0,
    );
    const mobileAac96 = TranscodeProfileSelection(
      id: 'p4',
      format: 'aac',
      bitRate: 96,
    );

    test('uses serverProfile on Wi-Fi and when adaptiveQuality is off', () {
      final wifiRes = resolveEffectiveQuality(
        AudioQualityPreset.max,
        flacTrack,
        serverProfile: serverOpus256,
        mobileServerProfile: mobileAac96,
        adaptiveQuality: true,
        network: NetworkCondition.wifi,
      );
      expect(wifiRes.source, PlaybackSource.stream);
      expect(wifiRes.effectiveFormat, 'opus');
      expect(wifiRes.effectiveBitrate, 256);
      expect(wifiRes.requestFormat, 'opus');
      expect(wifiRes.requestMaxBitRate, 256);

      final nonAdaptiveCellular = resolveEffectiveQuality(
        AudioQualityPreset.max,
        flacTrack,
        serverProfile: serverFlac,
        mobileServerProfile: mobileAac96,
        adaptiveQuality: false,
        network: NetworkCondition.cellular,
      );
      expect(nonAdaptiveCellular.source, PlaybackSource.stream);
      expect(nonAdaptiveCellular.effectiveFormat, 'flac');
      expect(nonAdaptiveCellular.effectiveBitrate, 0);
      expect(nonAdaptiveCellular.requestFormat, 'flac');
      expect(nonAdaptiveCellular.requestMaxBitRate, isNull);
    });

    test('uses mobileServerProfile on cellular when adaptiveQuality is on', () {
      final res = resolveEffectiveQuality(
        AudioQualityPreset.max,
        flacTrack,
        mobilePreset: AudioQualityPreset.mp3_192,
        serverProfile: serverOpus256,
        mobileServerProfile: mobileAac96,
        adaptiveQuality: true,
        network: NetworkCondition.cellular,
      );
      expect(res.source, PlaybackSource.stream);
      expect(res.effectiveFormat, 'aac');
      expect(res.effectiveBitrate, 96);
      expect(res.requestFormat, 'aac');
      expect(res.requestMaxBitRate, 96);
    });

    test('falls back on cellular when mobileServerProfile is null', () {
      final withMobilePreset = resolveEffectiveQuality(
        AudioQualityPreset.max,
        flacTrack,
        mobilePreset: AudioQualityPreset.mp3_192,
        serverProfile: serverOpus256,
        adaptiveQuality: true,
        network: NetworkCondition.cellular,
      );
      expect(withMobilePreset.requestFormat, 'mp3');
      expect(withMobilePreset.requestMaxBitRate, 192);

      final highServerProfile = resolveEffectiveQuality(
        AudioQualityPreset.max,
        flacTrack,
        serverProfile: serverOpus256,
        adaptiveQuality: true,
        network: NetworkCondition.cellular,
      );
      expect(highServerProfile.requestFormat, 'opus');
      expect(highServerProfile.requestMaxBitRate, 192);

      final losslessServerProfile = resolveEffectiveQuality(
        AudioQualityPreset.max,
        flacTrack,
        serverProfile: serverFlac,
        adaptiveQuality: true,
        network: NetworkCondition.cellular,
      );
      expect(losslessServerProfile.requestFormat, 'opus');
      expect(losslessServerProfile.requestMaxBitRate, 192);

      final lowServerProfile = resolveEffectiveQuality(
        AudioQualityPreset.max,
        flacTrack,
        serverProfile: serverOpus128,
        adaptiveQuality: true,
        network: NetworkCondition.cellular,
      );
      expect(lowServerProfile.requestFormat, 'opus');
      expect(lowServerProfile.requestMaxBitRate, 128);
    });

    test('downloaded tracks ignore server transcode profiles', () {
      final res = resolveEffectiveQuality(
        AudioQualityPreset.max,
        flacTrack,
        serverProfile: serverOpus256,
        mobileServerProfile: mobileAac96,
        isDownloaded: true,
        adaptiveQuality: true,
        network: NetworkCondition.cellular,
      );
      expect(res.source, PlaybackSource.download);
      expect(res.requestFormat, isNull);
      expect(res.requestMaxBitRate, isNull);
    });
  });
}
