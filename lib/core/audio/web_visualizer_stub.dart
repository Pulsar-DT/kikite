/// Non-web stub for [WebAudioVisualizer].
class WebAudioVisualizer {
  WebAudioVisualizer({
    required void Function(List<double> bands) onBands,
    required bool Function() isServerCorsSafe,
    void Function(String message)? logWarn,
  });

  bool get isAttached => false;
  bool get isAvailable => false;

  bool canAttachForCurrentOrigin() => false;

  void prepareMediaElements() {}

  void detach({bool closeContext = false}) {}

  void setEnabled(bool enabled, {required bool playing}) {}

  void setPlaying(bool playing) {}

  void dispose() {}
}
