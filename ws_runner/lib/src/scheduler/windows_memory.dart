import 'dart:ffi';

import 'package:ffi/ffi.dart';

/// Windows memory figures from `GlobalMemoryStatusEx`, in bytes.
class WindowsMemory {
  const WindowsMemory({
    required this.totalPhys,
    required this.availPhys,
    required this.availCommit,
  });

  final int totalPhys;
  final int availPhys;

  /// Commit left before the commit limit, past which allocations fail.
  final int availCommit;

  /// What a new process can take: free RAM, bounded by free commit.
  int get available => availPhys < availCommit ? availPhys : availCommit;
}

final class _MemoryStatusEx extends Struct {
  @Uint32()
  external int dwLength;
  @Uint32()
  external int dwMemoryLoad;
  @Uint64()
  external int ullTotalPhys;
  @Uint64()
  external int ullAvailPhys;
  @Uint64()
  external int ullTotalPageFile;
  @Uint64()
  external int ullAvailPageFile;
  @Uint64()
  external int ullTotalVirtual;
  @Uint64()
  external int ullAvailVirtual;
  @Uint64()
  external int ullAvailExtendedVirtual;
}

typedef _StatusNative = Int32 Function(Pointer<_MemoryStatusEx>);
typedef _StatusDart = int Function(Pointer<_MemoryStatusEx>);

/// Reads kernel32's `GlobalMemoryStatusEx`; `null` when it is unavailable.
WindowsMemory? readWindowsMemory() {
  try {
    final _StatusDart status = DynamicLibrary.open('kernel32.dll')
        .lookupFunction<_StatusNative, _StatusDart>('GlobalMemoryStatusEx');
    final Pointer<_MemoryStatusEx> p = calloc<_MemoryStatusEx>();
    try {
      p.ref.dwLength = sizeOf<_MemoryStatusEx>();
      if (status(p) == 0) {
        return null;
      }
      return WindowsMemory(
        totalPhys: p.ref.ullTotalPhys,
        availPhys: p.ref.ullAvailPhys,
        availCommit: p.ref.ullAvailPageFile,
      );
    } finally {
      calloc.free(p);
    }
  } on Object {
    return null;
  }
}
