import 'dart:ffi' as ffi;
import 'dart:io';

typedef _SetThreadExecutionStateNative = ffi.Uint32 Function(ffi.Uint32 esFlags);
typedef _SetThreadExecutionStateDart = int Function(int esFlags);

const int _esContinuous = 0x80000000;
const int _esSystemRequired = 0x00000001;

_SetThreadExecutionStateDart? _setThreadExecutionStateFn;
bool _lookupAttempted = false;

_SetThreadExecutionStateDart? _resolveSetThreadExecutionState() {
  if (!Platform.isWindows) return null;
  if (_lookupAttempted) return _setThreadExecutionStateFn;
  _lookupAttempted = true;
  try {
    final kernel32 = ffi.DynamicLibrary.open('kernel32.dll');
    _setThreadExecutionStateFn = kernel32
        .lookupFunction<
          _SetThreadExecutionStateNative,
          _SetThreadExecutionStateDart
        >('SetThreadExecutionState');
  } catch (_) {
    _setThreadExecutionStateFn = null;
  }
  return _setThreadExecutionStateFn;
}

/// Calls Win32 `SetThreadExecutionState` to prevent or allow system sleep.
bool setWindowsWakeLock(bool active) {
  final fn = _resolveSetThreadExecutionState();
  if (fn == null) return false;
  final flags = active ? (_esContinuous | _esSystemRequired) : _esContinuous;
  return fn(flags) != 0;
}
