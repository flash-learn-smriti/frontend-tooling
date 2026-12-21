library;

import 'dart:convert';
import 'dart:io' show Platform;

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:path/path.dart' as p;

const List<String> sdkManifestEntries = <String>[
  'bin/flutter',
  'bin/dart',
  'bin/internal',
  'bin/dartaotruntime',
  'bin/snapshots',
  'bin/cache/dart-sdk/bin/dart',
  'bin/cache/dart-sdk/bin/dartvm',
  'bin/cache/dart-sdk/bin/dartaotruntime',
  'bin/cache/dart-sdk/bin/snapshots',
  'bin/cache/flutter_tools.snapshot',
];

Future<Map<String, String>> sdkManifest(
  Shell shell,
  String sdk, {
  required FileStore files,
}) async {
  Iterable<String> filesOf(String rel) {
    final String path = p.join(sdk, rel);
    final EntryType type = files.type(path);
    if (type == EntryType.file) {
      return <String>[rel];
    }
    if (type != EntryType.directory) {
      return const <String>[];
    }
    return <String>[
      for (final FileEntry e in files.list(path, recursive: true).orThrow())
        if (e.type == EntryType.file) p.relative(e.path, from: sdk),
    ];
  }

  final List<String> names = sdkManifestEntries.expand(filesOf).toList()
    ..sort();
  if (names.isEmpty) {
    return <String, String>{};
  }
  final bool shasum = Platform.isMacOS;
  final ProcResult r = await shell.run(
    shasum ? 'shasum' : 'sha256sum',
    <String>[
      if (shasum) ...<String>['-a', '256'],
      '--',
      ...names,
    ],
    cwd: sdk,
  );
  if (!r.ok) {
    throw GateError('the checksum over the Flutter SDK failed: ${r.output}');
  }
  return <String, String>{
    for (final String line in const LineSplitter().convert(r.stdout))
      if (RegExp(r'^([0-9a-f]{64}) [ *](.+)$').firstMatch(line)
          case final RegExpMatch m?)
        m[2]!: m[1]!,
  };
}

String flutterVersionOf(String sdk, {required FileStore files}) {
  final String f = p.join(sdk, 'bin', 'cache', 'flutter.version.json');
  try {
    final Object? v = (jsonDecode(
      files.read(f).orThrow(),
    ) as Map<String, Object?>)['frameworkVersion'];
    if (v is String && RegExp(r'^[\w.+-]+$').hasMatch(v)) {
      return v;
    }
  } on Object {
    // ponytail: Falls through to no version when the SDK has never run, since a
    // fresh SDK has no `bin/cache/flutter.version.json` yet.
  }
  return files
      .read(p.join(sdk, 'version'))
      .fold(
        (_) => 'unknown',
        (String v) =>
            RegExp(r'^[\w.+-]+$').hasMatch(v.trim()) ? v.trim() : 'unknown',
      );
}

Future<List<String>> verifySdk(
  Shell shell,
  String sdk, {
  required FileStore files,
  required HostEnvironment host,
  String? manifestPath,
}) async {
  final String file =
      manifestPath ??
      StatePaths.sdkManifest(flutterVersionOf(sdk, files: files), host: host);
  final Map<String, String> now = await sdkManifest(shell, sdk, files: files);
  if (!files.exists(file)) {
    writeAtomic(
      file,
      const JsonEncoder.withIndent('  ')
          .convert(<String, Object>{'sdk': sdk, 'files': now}),
      files: files,
    );
    return <String>[];
  }
  final Map<String, Object?> recorded = Map<String, Object?>.from(
    (jsonDecode(files.read(file).orThrow()) as Map<String, Object?>)['files']!
        as Map<String, Object?>,
  );
  return <String>[
    for (final String rel in <String>{...recorded.keys, ...now.keys})
      if (recorded[rel] != now[rel]) rel,
  ]..sort();
}

String sdkChangedDetails(
  String sdk,
  List<String> changed, {
  required HostEnvironment host,
  required FileStore files,
}) =>
    '${<String>[for (final String f in changed.take(20)) '- $f'].join('\n')}\n'
    'Reinstall the SDK (`mise install flutter@${flutterVersionOf(sdk, files: files)} '
    '--force`), then delete '
    '${StatePaths.sdkManifest(flutterVersionOf(sdk, files: files), host: host)}.';

Future<void> requireSdkUnchanged(
  Shell shell,
  String sdk, {
  required HostEnvironment host,
  required FileStore files,
}) async {
  final List<String> changed = await verifySdk(
    shell,
    sdk,
    host: host,
    files: files,
  );
  if (changed.isEmpty) {
    return;
  }
  throw GateError(
    '$sdkChangedReason:\n${sdkChangedDetails(sdk, changed, host: host, files: files)}',
  );
}

const String sdkChangedReason =
    'the Flutter SDK changed since its manifest was recorded';
