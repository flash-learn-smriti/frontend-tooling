import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:ws_runner/src/scheduler/windows_memory.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

// quality-ignore: parameter-count — runner, readFile, windowsMemory and files are independent injected collaborators of one probe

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
  HostFiles files = const IoHostFiles(),
}) async {
  if (operatingSystem == 'macos') {
    final int? memory = await _sysctl(runner, workingDirectory, 'hw.memsize');
    final int cores = await _macosCores(
      runner,
      workingDirectory,
      fallbackCores,
    );
    return MachineResources(cores: cores, memoryBytes: memory);
  }
  if (operatingSystem == 'linux') {
    try {
      final String text = await (readFile ?? _fileReader(files))(
        '/proc/meminfo',
      );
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

Future<int?> _sysctl(
  ProcessRunner runner,
  String workingDirectory,
  String key,
) async {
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

Future<int> _macosCores(
  ProcessRunner runner,
  String workingDirectory,
  int fallbackCores,
) async {
  final int? levels = await _sysctl(runner, workingDirectory, 'hw.nperflevels');
  if (levels == null || levels <= 1) {
    return fallbackCores;
  }
  final int? performance = await _performanceCores(
    runner,
    workingDirectory,
    levels,
  );
  return performance != null && performance > 0 ? performance : fallbackCores;
}

Future<int?> _performanceCores(
  ProcessRunner runner,
  String workingDirectory,
  int levels,
) async {
  int sum = 0;
  for (int i = 0; i < levels - 1; i++) {
    final int? n = await _sysctl(
      runner,
      workingDirectory,
      'hw.perflevel$i.physicalcpu',
    );
    if (n == null) {
      return null;
    }
    sum += n;
  }
  return sum;
}

/// The memory a new process can take right now, or `null` where it is not
/// read (macOS, whose compressor makes free memory a poor guide).
Future<int?> availableMemory({
  required String operatingSystem,
  Future<String> Function(String path)? readFile,
  WindowsMemory? Function()? windowsMemory,
  HostFiles files = const IoHostFiles(),
}) async {
  if (operatingSystem == 'linux') {
    try {
      return parseMemAvailable(
        await (readFile ?? _fileReader(files))('/proc/meminfo'),
      );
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

Future<String> Function(String path) _fileReader(HostFiles files) =>
    (String path) => files.file(path).readAsString();
