import 'dart:io';

import 'package:ws_runner/src/process/process_runner.dart';
import 'package:ws_runner/src/scheduler/windows_memory.dart';

/// What the machine offers a run: usable cores and, when known, total and
/// currently available memory.
class MachineResources {
  const MachineResources({
    required this.cores,
    this.memoryBytes,
    this.availableBytes,
  });

  final int cores;
  final int? memoryBytes;
  final int? availableBytes;
}

/// Reads the machine through [runner] (macOS `sysctl`), [readFile]
/// (Linux `/proc/meminfo`) and [windowsMemory] (`GlobalMemoryStatusEx`);
/// every failure falls back to [fallbackCores] and unknown memory.
Future<MachineResources> probeMachine({
  required ProcessRunner runner,
  required String workingDirectory,
  required int fallbackCores,
  required String operatingSystem,
  Future<String> Function(String path)? readFile,
  WindowsMemory? Function()? windowsMemory,
}) async {
  Future<int?> sysctl(String key) async {
    try {
      final ProcessOutput r = await runner.run('sysctl', <String>[
        '-n',
        key,
      ], workingDirectory: workingDirectory);
      return r.exitCode == 0 ? int.tryParse(r.output.trim()) : null;
    } on Object {
      return null;
    }
  }

  if (operatingSystem == 'macos') {
    final int? memory = await sysctl('hw.memsize');
    int cores = fallbackCores;
    final int? levels = await sysctl('hw.nperflevels');
    if (levels != null && levels > 1) {
      int sum = 0;
      for (int i = 0; i < levels - 1; i++) {
        final int? n = await sysctl('hw.perflevel$i.physicalcpu');
        if (n == null) {
          sum = 0;
          break;
        }
        sum += n;
      }
      if (sum > 0) {
        cores = sum;
      }
    }
    return MachineResources(cores: cores, memoryBytes: memory);
  }
  if (operatingSystem == 'linux') {
    try {
      final String text = await (readFile ?? _readFile)('/proc/meminfo');
      return MachineResources(
        cores: fallbackCores,
        memoryBytes: parseMemTotal(text),
        availableBytes: parseMemAvailable(text),
      );
    } on Object {
      return MachineResources(cores: fallbackCores);
    }
  }
  if (operatingSystem == 'windows') {
    final WindowsMemory? m = (windowsMemory ?? readWindowsMemory)();
    return MachineResources(
      cores: fallbackCores,
      memoryBytes: m?.totalPhys,
      availableBytes: m?.available,
    );
  }
  return MachineResources(cores: fallbackCores);
}

/// The memory a new process can take right now, or `null` where it is not
/// read (macOS, whose compressor makes free memory a poor guide).
Future<int?> availableMemory({
  required String operatingSystem,
  Future<String> Function(String path)? readFile,
  WindowsMemory? Function()? windowsMemory,
}) async {
  if (operatingSystem == 'linux') {
    try {
      return parseMemAvailable(await (readFile ?? _readFile)('/proc/meminfo'));
    } on Object {
      return null;
    }
  }
  if (operatingSystem == 'windows') {
    return (windowsMemory ?? readWindowsMemory)()?.available;
  }
  return null;
}

/// The `MemTotal` of a `/proc/meminfo` text in bytes, or `null`.
int? parseMemTotal(String meminfo) => _meminfo(meminfo, 'MemTotal');

/// The `MemAvailable` of a `/proc/meminfo` text in bytes, or `null`.
int? parseMemAvailable(String meminfo) => _meminfo(meminfo, 'MemAvailable');

int? _meminfo(String meminfo, String key) {
  final RegExpMatch? m = RegExp(
    '^$key:\\s+(\\d+)\\s*kB',
    multiLine: true,
  ).firstMatch(meminfo);
  final int? kb = m == null ? null : int.tryParse(m.group(1)!);
  return kb == null ? null : kb * 1024;
}

Future<String> _readFile(String path) => File(path).readAsString();
