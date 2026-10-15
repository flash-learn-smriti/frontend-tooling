/// Trust on first use for the Flutter SDK executables the orchestrator runs
/// outside any sandbox (W60). Neither sandbox can write them; the manifest
/// catches anything that did anyway before the next unsandboxed call.
library;

import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;

import '../result.dart';
import '../shell.dart';
import 'paths.dart';
import 'state_file.dart';

/// What `flutter`, `dart` and `dart compile` execute, relative to the SDK
/// root. A directory stands for every file under it. Not the whole SDK:
/// it is gigabytes, and these are what run.
const sdkManifestEntries = [
  'bin/flutter',
  'bin/dart',
  'bin/internal',
  'bin/cache/dart-sdk/bin/dart',
  'bin/cache/dart-sdk/bin/dartvm',
  'bin/cache/dart-sdk/bin/dartaotruntime',
  'bin/cache/dart-sdk/bin/snapshots',
  'bin/cache/flutter_tools.snapshot',
];

/// SHA-256 of every existing [sdkManifestEntries] file, by relative path.
Future<Map<String, String>> sdkManifest(
  Shell shell,
  String sdk, {
  FileStore files = const IoFileStore(),
}) async {
  Iterable<String> filesOf(String rel) {
    final path = p.join(sdk, rel);
    final type = files.type(path);
    if (type == EntryType.file) return [rel];
    if (type != EntryType.directory) return const [];
    return [
      for (final e in files.list(path, recursive: true).orThrow())
        if (e.type == EntryType.file) p.relative(e.path, from: sdk),
    ];
  }

  final names = sdkManifestEntries.expand(filesOf).toList()..sort();
  if (names.isEmpty) return {};
  final r = await shell.run('sha256sum', ['--', ...names], cwd: sdk);
  if (!r.ok) {
    throw GateError('sha256sum over the Flutter SDK failed: ${r.output}');
  }
  return {
    for (final line in const LineSplitter().convert(r.stdout))
      if (RegExp(r'^([0-9a-f]{64}) [ *](.+)$').firstMatch(line) case final m?)
        m[2]!: m[1]!,
  };
}

/// The `frameworkVersion` the SDK reports in `bin/cache/flutter.version.json`;
/// agents cannot write that file.
String flutterVersionOf(String sdk, {FileStore files = const IoFileStore()}) {
  final f = p.join(sdk, 'bin', 'cache', 'flutter.version.json');
  try {
    final v = (jsonDecode(files.read(f).orThrow()) as Map)['frameworkVersion'];
    if (v is String && RegExp(r'^[\w.+-]+$').hasMatch(v)) return v;
  } on Object {
    // Fall through: an SDK that never ran has no version file yet.
  }
  return 'unknown';
}

/// The files that differ from the SDK's recorded manifest: changed, added or
/// gone. With no manifest yet, records one and reports nothing.
Future<List<String>> verifySdk(
  Shell shell,
  String sdk, {
  String? manifestPath,
  FileStore files = const IoFileStore(),
}) async {
  final file =
      manifestPath ??
      StatePaths.sdkManifest(flutterVersionOf(sdk, files: files));
  final now = await sdkManifest(shell, sdk, files: files);
  if (!files.exists(file)) {
    writeAtomic(
      file,
      const JsonEncoder.withIndent('  ').convert({'sdk': sdk, 'files': now}),
      files: files,
    );
    return [];
  }
  final recorded = Map<String, Object?>.from(
    (jsonDecode(files.read(file).orThrow()) as Map)['files'] as Map,
  );
  return [
    for (final rel in {...recorded.keys, ...now.keys})
      if (recorded[rel] != now[rel]) rel,
  ]..sort();
}

/// What to tell the operator when [verifySdk] reported [changed].
String sdkChangedDetails(String sdk, List<String> changed) =>
    '${[for (final f in changed.take(20)) '- $f'].join('\n')}\n'
    'Reinstall the SDK (`mise install flutter@${flutterVersionOf(sdk)} '
    '--force`), then delete '
    '${StatePaths.sdkManifest(flutterVersionOf(sdk))}.';

/// [verifySdk] for a command with no chain to halt: throws a [GateError].
Future<void> requireSdkUnchanged(Shell shell, String sdk) async {
  final changed = await verifySdk(shell, sdk);
  if (changed.isEmpty) return;
  throw GateError('$sdkChangedReason:\n${sdkChangedDetails(sdk, changed)}');
}

const sdkChangedReason =
    'the Flutter SDK changed since its manifest was recorded';
