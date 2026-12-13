import 'dart:typed_data';

/// Platform stub for the Windows Discord IPC named-pipe transport.
class WindowsDiscordPipe {
  WindowsDiscordPipe._();

  /// Returns standard Windows named pipe paths `\\.\pipe\discord-ipc-0`..`9`.
  static List<String> defaultPipeCandidates() => List<String>.generate(
    10,
    (i) => r'\\.\pipe\discord-ipc-' '$i',
  );

  /// Always returns `null` on non-FFI platforms (such as Web).
  static WindowsDiscordPipe? tryOpen(String pipeName) => null;

  bool get isOpen => false;

  bool writeAll(Uint8List bytes) => false;

  /// Returns available bytes, an empty [Uint8List] if none are ready, or `null`
  /// if the pipe has closed or errored.
  Uint8List? readAvailable() => null;

  void close() {}
}
