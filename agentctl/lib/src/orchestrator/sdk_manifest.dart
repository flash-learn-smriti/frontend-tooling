/// Trust on first use for the Flutter SDK executables the orchestrator runs
/// outside any sandbox (W60). Neither sandbox can write them; the manifest
/// catches anything that did anyway before the next unsandboxed call.
library;

import 'dart:convert';
import 'dart:io';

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
Future<Map<String, String>> sdkManifest(Shell shell, String sdk) async {
  Iterable<String> filesOf(String rel) {
    final path = p.join(sdk, rel);
    if (FileSystemEntity.isFileSync(path)) return [rel];
    if (!FileSystemEntity.isDirectorySync(path)) return const [];
    return [
      for (final e in Directory(path).listSync(recursive: true))
        if (e is File) p.relative(e.path, from: sdk),
    ];
  }

  final files = sdkManifestEntries.expand(filesOf).toList()..sort();
  if (files.isEmpty) return {};
  final r = await shell.run('sha256sum', ['--', ...files], cwd: sdk);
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
String flutterVersionOf(String sdk) {
  final f = File(p.join(sdk, 'bin', 'cache', 'flutter.version.json'));
  try {
    final v = (jsonDecode(f.readAsStringSync()) as Map)['frameworkVersion'];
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
}) async {
  final file = File(
    manifestPath ?? StatePaths.sdkManifest(flutterVersionOf(sdk)),
  );
  final now = await sdkManifest(shell, sdk);
  if (!file.existsSync()) {
    writeAtomic(
      file.path,
      const JsonEncoder.withIndent('  ').convert({'sdk': sdk, 'files': now}),
    );
    return [];
  }
  final recorded = Map<String, Object?>.from(
    (jsonDecode(file.readAsStringSync()) as Map)['files'] as Map,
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
