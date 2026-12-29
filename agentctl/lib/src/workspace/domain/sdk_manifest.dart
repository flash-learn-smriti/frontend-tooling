library;

import 'dart:convert';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:crypto/crypto.dart';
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

Map<String, String> sdkManifest(String sdk, {required FileStore files}) =>
    <String, String>{
      for (final String name in _manifestNames(sdk, files))
        name: _digestOf(sdk, name, files),
    };

List<String> _manifestNames(String sdk, FileStore files) =>
    sdkManifestEntries
        .expand((String rel) => _filesOf(sdk, rel, files))
        .toList()
      ..sort();

String _digestOf(String sdk, String name, FileStore files) =>
    sha256.convert(files.readBytes(p.join(sdk, name)).orThrow()).toString();

Iterable<String> _filesOf(String sdk, String rel, FileStore files) {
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
      if (e.type == EntryType.file)
        p.posix.joinAll(p.split(p.relative(e.path, from: sdk))),
  ];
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
  String sdk, {
  required FileStore files,
  required HostEnvironment host,
  String? manifestPath,
}) async {
  final String file =
      manifestPath ??
      StatePaths.sdkManifest(flutterVersionOf(sdk, files: files), host: host);
  final Map<String, String> now = sdkManifest(sdk, files: files);
  if (!files.exists(file)) {
    writeAtomic(
      file,
      const JsonEncoder.withIndent('  ')
          .convert(<String, Object>{'sdk': sdk, 'files': now}),
      files: files,
    );
    return <String>[];
  }
  return _changedFiles(_recordedFiles(files.read(file).orThrow()), now);
}

Map<String, Object?> _recordedFiles(String text) => Map<String, Object?>.from(
  (jsonDecode(text) as Map<String, Object?>)['files']! as Map<String, Object?>,
);

List<String> _changedFiles(
  Map<String, Object?> recorded,
  Map<String, String> now,
) => <String>[
  for (final String rel in <String>{...recorded.keys, ...now.keys})
    if (recorded[rel] != now[rel]) rel,
]..sort();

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
  String sdk, {
  required HostEnvironment host,
  required FileStore files,
}) async {
  final List<String> changed = await verifySdk(sdk, host: host, files: files);
  if (changed.isEmpty) {
    return;
  }
  throw GateError(
    '$sdkChangedReason:\n${sdkChangedDetails(sdk, changed, host: host, files: files)}',
  );
}

const String sdkChangedReason =
    'the Flutter SDK changed since its manifest was recorded';
