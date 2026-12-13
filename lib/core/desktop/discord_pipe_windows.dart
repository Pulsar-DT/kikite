import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

typedef _GetProcessHeapNative = ffi.IntPtr Function();
typedef _GetProcessHeapDart = int Function();

typedef _HeapAllocNative =
    ffi.Pointer<ffi.Uint8> Function(
      ffi.IntPtr hHeap,
      ffi.Uint32 dwFlags,
      ffi.Size dwBytes,
    );
typedef _HeapAllocDart =
    ffi.Pointer<ffi.Uint8> Function(int hHeap, int dwFlags, int dwBytes);

typedef _HeapFreeNative =
    ffi.Int32 Function(
      ffi.IntPtr hHeap,
      ffi.Uint32 dwFlags,
      ffi.Pointer<ffi.Void> lpMem,
    );
typedef _HeapFreeDart =
    int Function(int hHeap, int dwFlags, ffi.Pointer<ffi.Void> lpMem);

typedef _CreateFileWNative =
    ffi.IntPtr Function(
      ffi.Pointer<ffi.Uint16> lpFileName,
      ffi.Uint32 dwDesiredAccess,
      ffi.Uint32 dwShareMode,
      ffi.Pointer<ffi.Void> lpSecurityAttributes,
      ffi.Uint32 dwCreationDisposition,
      ffi.Uint32 dwFlagsAndAttributes,
      ffi.IntPtr hTemplateFile,
    );
typedef _CreateFileWDart =
    int Function(
      ffi.Pointer<ffi.Uint16> lpFileName,
      int dwDesiredAccess,
      int dwShareMode,
      ffi.Pointer<ffi.Void> lpSecurityAttributes,
      int dwCreationDisposition,
      int dwFlagsAndAttributes,
      int hTemplateFile,
    );

typedef _WriteFileNative =
    ffi.Int32 Function(
      ffi.IntPtr hFile,
      ffi.Pointer<ffi.Uint8> lpBuffer,
      ffi.Uint32 nNumberOfBytesToWrite,
      ffi.Pointer<ffi.Uint32> lpNumberOfBytesWritten,
      ffi.Pointer<ffi.Void> lpOverlapped,
    );
typedef _WriteFileDart =
    int Function(
      int hFile,
      ffi.Pointer<ffi.Uint8> lpBuffer,
      int nNumberOfBytesToWrite,
      ffi.Pointer<ffi.Uint32> lpNumberOfBytesWritten,
      ffi.Pointer<ffi.Void> lpOverlapped,
    );

typedef _ReadFileNative =
    ffi.Int32 Function(
      ffi.IntPtr hFile,
      ffi.Pointer<ffi.Uint8> lpBuffer,
      ffi.Uint32 nNumberOfBytesToRead,
      ffi.Pointer<ffi.Uint32> lpNumberOfBytesRead,
      ffi.Pointer<ffi.Void> lpOverlapped,
    );
typedef _ReadFileDart =
    int Function(
      int hFile,
      ffi.Pointer<ffi.Uint8> lpBuffer,
      int nNumberOfBytesToRead,
      ffi.Pointer<ffi.Uint32> lpNumberOfBytesRead,
      ffi.Pointer<ffi.Void> lpOverlapped,
    );

typedef _PeekNamedPipeNative =
    ffi.Int32 Function(
      ffi.IntPtr hNamedPipe,
      ffi.Pointer<ffi.Void> lpBuffer,
      ffi.Uint32 nBufferSize,
      ffi.Pointer<ffi.Uint32> lpBytesRead,
      ffi.Pointer<ffi.Uint32> lpTotalBytesAvail,
      ffi.Pointer<ffi.Uint32> lpBytesLeftThisMessage,
    );
typedef _PeekNamedPipeDart =
    int Function(
      int hNamedPipe,
      ffi.Pointer<ffi.Void> lpBuffer,
      int nBufferSize,
      ffi.Pointer<ffi.Uint32> lpBytesRead,
      ffi.Pointer<ffi.Uint32> lpTotalBytesAvail,
      ffi.Pointer<ffi.Uint32> lpBytesLeftThisMessage,
    );

typedef _CloseHandleNative = ffi.Int32 Function(ffi.IntPtr hObject);
typedef _CloseHandleDart = int Function(int hObject);

class _Kernel32PipeBindings {
  _Kernel32PipeBindings._(ffi.DynamicLibrary lib)
    : getProcessHeap = lib
          .lookupFunction<_GetProcessHeapNative, _GetProcessHeapDart>(
            'GetProcessHeap',
          ),
      heapAlloc = lib.lookupFunction<_HeapAllocNative, _HeapAllocDart>(
        'HeapAlloc',
      ),
      heapFree = lib.lookupFunction<_HeapFreeNative, _HeapFreeDart>('HeapFree'),
      createFileW = lib.lookupFunction<_CreateFileWNative, _CreateFileWDart>(
        'CreateFileW',
      ),
      writeFile = lib.lookupFunction<_WriteFileNative, _WriteFileDart>(
        'WriteFile',
      ),
      readFile = lib.lookupFunction<_ReadFileNative, _ReadFileDart>('ReadFile'),
      peekNamedPipe = lib
          .lookupFunction<_PeekNamedPipeNative, _PeekNamedPipeDart>(
            'PeekNamedPipe',
          ),
      closeHandle = lib.lookupFunction<_CloseHandleNative, _CloseHandleDart>(
        'CloseHandle',
      );

  static _Kernel32PipeBindings? _instance;

  static _Kernel32PipeBindings? get instance {
    if (!Platform.isWindows) return null;
    if (_instance != null) return _instance;
    try {
      _instance = _Kernel32PipeBindings._(
        ffi.DynamicLibrary.open('kernel32.dll'),
      );
      return _instance;
    } catch (_) {
      return null;
    }
  }

  final _GetProcessHeapDart getProcessHeap;
  final _HeapAllocDart heapAlloc;
  final _HeapFreeDart heapFree;
  final _CreateFileWDart createFileW;
  final _WriteFileDart writeFile;
  final _ReadFileDart readFile;
  final _PeekNamedPipeDart peekNamedPipe;
  final _CloseHandleDart closeHandle;

  ffi.Pointer<ffi.Uint8> alloc(int byteLength) {
    final heap = getProcessHeap();
    if (heap == 0) return ffi.nullptr;
    return heapAlloc(heap, 0x00000008 /* HEAP_ZERO_MEMORY */, byteLength);
  }

  void free(ffi.Pointer<ffi.Void> ptr) {
    if (ptr == ffi.nullptr) return;
    final heap = getProcessHeap();
    if (heap != 0) {
      heapFree(heap, 0, ptr);
    }
  }

  ffi.Pointer<ffi.Uint16> toUtf16(String value) {
    final units = value.codeUnits;
    final buf = alloc((units.length + 1) * 2);
    if (buf == ffi.nullptr) return ffi.nullptr;
    final ptr = buf.cast<ffi.Uint16>();
    final view = ptr.asTypedList(units.length + 1);
    for (var i = 0; i < units.length; i++) {
      view[i] = units[i];
    }
    view[units.length] = 0;
    return ptr;
  }
}

/// Pure `dart:ffi` Windows named-pipe transport for Discord IPC (`\\.\pipe\discord-ipc-0`..`9`).
class WindowsDiscordPipe {
  WindowsDiscordPipe._(this._bindings, this._handle);

  static const int _genericReadWrite = 0xC0000000;
  static const int _openExisting = 3;
  static const int _invalidHandleValue = -1;
  static const int _maxReadChunk = 64 * 1024;

  final _Kernel32PipeBindings _bindings;
  int _handle;

  /// Returns standard Windows named pipe paths `\\.\pipe\discord-ipc-0`..`9`.
  static List<String> defaultPipeCandidates() => List<String>.generate(
    10,
    (i) => r'\\.\pipe\discord-ipc-' '$i',
  );

  /// Attempts to open [pipeName] for synchronous read/write IPC.
  static WindowsDiscordPipe? tryOpen(String pipeName) {
    if (!Platform.isWindows) return null;
    final bindings = _Kernel32PipeBindings.instance;
    if (bindings == null) return null;
    final namePtr = bindings.toUtf16(pipeName);
    if (namePtr == ffi.nullptr) return null;
    try {
      final handle = bindings.createFileW(
        namePtr,
        _genericReadWrite,
        0,
        ffi.nullptr,
        _openExisting,
        0,
        0,
      );
      if (handle == _invalidHandleValue || handle == 0) {
        return null;
      }
      return WindowsDiscordPipe._(bindings, handle);
    } finally {
      bindings.free(namePtr.cast());
    }
  }

  bool get isOpen => _handle != _invalidHandleValue && _handle != 0;

  /// Writes all [bytes] to the named pipe. Returns `false` if the pipe fails.
  bool writeAll(Uint8List bytes) {
    if (!isOpen) return false;
    if (bytes.isEmpty) return true;
    final buf = _bindings.alloc(bytes.length);
    final writtenPtr = _bindings.alloc(4).cast<ffi.Uint32>();
    if (buf == ffi.nullptr || writtenPtr == ffi.nullptr) {
      _bindings.free(buf.cast());
      _bindings.free(writtenPtr.cast());
      return false;
    }
    try {
      buf.asTypedList(bytes.length).setAll(0, bytes);
      var offset = 0;
      while (offset < bytes.length) {
        writtenPtr.value = 0;
        final ok = _bindings.writeFile(
          _handle,
          ffi.Pointer<ffi.Uint8>.fromAddress(buf.address + offset),
          bytes.length - offset,
          writtenPtr,
          ffi.nullptr,
        );
        if (ok == 0) return false;
        final n = writtenPtr.value;
        if (n <= 0) return false;
        offset += n;
      }
      return true;
    } finally {
      _bindings.free(buf.cast());
      _bindings.free(writtenPtr.cast());
    }
  }

  /// Peeks and reads any immediately available bytes without blocking.
  ///
  /// Returns an empty [Uint8List] when no data is waiting, or `null` if the
  /// pipe has closed or encountered an error.
  Uint8List? readAvailable() {
    if (!isOpen) return null;
    final availPtr = _bindings.alloc(4).cast<ffi.Uint32>();
    if (availPtr == ffi.nullptr) return null;
    try {
      availPtr.value = 0;
      final peekOk = _bindings.peekNamedPipe(
        _handle,
        ffi.nullptr,
        0,
        ffi.nullptr,
        availPtr,
        ffi.nullptr,
      );
      if (peekOk == 0) return null;
      final available = availPtr.value;
      if (available == 0) return Uint8List(0);

      final toRead = available > _maxReadChunk ? _maxReadChunk : available;
      final buf = _bindings.alloc(toRead);
      final readPtr = _bindings.alloc(4).cast<ffi.Uint32>();
      if (buf == ffi.nullptr || readPtr == ffi.nullptr) {
        _bindings.free(buf.cast());
        _bindings.free(readPtr.cast());
        return null;
      }
      try {
        readPtr.value = 0;
        final readOk = _bindings.readFile(
          _handle,
          buf,
          toRead,
          readPtr,
          ffi.nullptr,
        );
        if (readOk == 0) return null;
        final count = readPtr.value;
        if (count == 0) return Uint8List(0);
        return Uint8List.fromList(buf.asTypedList(count));
      } finally {
        _bindings.free(buf.cast());
        _bindings.free(readPtr.cast());
      }
    } finally {
      _bindings.free(availPtr.cast());
    }
  }

  /// Closes the underlying Win32 pipe handle.
  void close() {
    if (!isOpen) return;
    final handle = _handle;
    _handle = _invalidHandleValue;
    _bindings.closeHandle(handle);
  }
}
