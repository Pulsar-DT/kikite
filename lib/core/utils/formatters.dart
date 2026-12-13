/// Formats a [Duration] as `m:ss`, or `h:mm:ss` when `>= 1 hour`.
///
/// Negative durations are clamped to `0:00`.
String formatDuration(Duration d) {
  final totalSeconds = d.isNegative ? 0 : d.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final secStr = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    final minStr = minutes.toString().padLeft(2, '0');
    return '$hours:$minStr:$secStr';
  }
  return '$minutes:$secStr';
}

/// Formats a duration given in whole [seconds] via [formatDuration].
String formatDurationSeconds(int seconds) =>
    formatDuration(Duration(seconds: seconds));

/// Formats a byte count using binary units (`B`, `KB`, `MB`, `GB`).
///
/// Negative values are clamped to `0 B`.
String formatBytes(int bytes) {
  final clamped = bytes < 0 ? 0 : bytes;
  const kb = 1024;
  const mb = 1024 * 1024;
  const gb = 1024 * 1024 * 1024;
  if (clamped < kb) {
    return '$clamped B';
  }
  if (clamped < mb) {
    return '${(clamped / kb).toStringAsFixed(1)} KB';
  }
  if (clamped < gb) {
    return '${(clamped / mb).toStringAsFixed(1)} MB';
  }
  return '${(clamped / gb).toStringAsFixed(2)} GB';
}
