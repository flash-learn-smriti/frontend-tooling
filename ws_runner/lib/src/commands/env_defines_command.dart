import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

/// `ws env-defines`: the inputs of [runEnvDefines].
class EnvDefinesOptions {
  const EnvDefinesOptions({
    required this.root,
    required this.host,
    required this.env,
  });

  /// The host root; secretspec runs here, so it reads the host's manifest.
  final String root;

  /// Supplies `secrets.out_dir`.
  final HostConfig host;

  /// The profile name, which is also the `ENV` the app is built for.
  final String env;
}

const int _cmdNotFound = 9009;

const String _missingBinary =
    'secretspec is not on PATH; run `mise install` in the frontend checkout';

final RegExp _envName = RegExp(r'^[A-Za-z0-9_-]+$');

/// Exports the secrets of [EnvDefinesOptions.env] through secretspec into
/// `<out_dir>/<env>.json`, a flat JSON object for `--dart-define-from-file`,
/// readable by its owner only. Prints the file's absolute path and nothing
/// else; values never reach the output.
Future<int> runEnvDefines(
  EnvDefinesOptions options, {
  required ProcessRunner runner,
  required StringSink out,
  required StringSink err,
  HostFiles files = const IoHostFiles(),
}) async {
  final String? outDir = options.host.secretsOutDir;
  if (outDir == null) {
    err.writeln('tooling.yaml has no secrets section (secrets.out_dir)');
    return 1;
  }
  if (!_envName.hasMatch(options.env)) {
    err.writeln('ENV must be letters, digits, _ or -: ${options.env}');
    return 1;
  }
  final Map<String, String>? values = await _exportValues(
    options,
    runner: runner,
    err: err,
  );
  if (values == null) {
    return 1;
  }
  final String path = p.joinAll(<String>[
    options.root,
    ...p.posix.split(outDir),
    '${options.env}.json',
  ]);
  final File file = files.file(path)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('');
  if (!await _restrictToOwner(path, err)) {
    return 1;
  }
  file.writeAsStringSync(jsonEncode(values));
  out.writeln(p.normalize(p.absolute(path)));
  return 0;
}

Future<Map<String, String>?> _exportValues(
  EnvDefinesOptions options, {
  required ProcessRunner runner,
  required StringSink err,
}) async {
  final ProcessOutput r;
  try {
    r = await runner.run('secretspec', <String>[
      'export',
      '-P',
      options.env,
      '--format',
      'json',
      '--reason',
      'ws env-defines: dart-defines for ENV=${options.env}',
    ], workingDirectory: options.root);
  } on ProcessException {
    err.writeln(_missingBinary);
    return null;
  }
  if (r.exitCode == _cmdNotFound) {
    err.writeln(_missingBinary);
    return null;
  }
  if (r.exitCode != 0) {
    err
      ..writeln(r.output.trimRight())
      ..writeln(
        'secretspec export failed (exit ${r.exitCode}); fix the keys it names, '
        'then run `just env-check` to see what is missing',
      );
    return null;
  }
  return _parseValues(r.stdout, err);
}

Map<String, String>? _parseValues(String stdout, StringSink err) {
  final Object? decoded;
  try {
    decoded = jsonDecode(stdout);
  } on FormatException {
    err.writeln('secretspec export did not print JSON');
    return null;
  }
  if (decoded is! Map<String, Object?>) {
    err.writeln('secretspec export did not print a JSON object');
    return null;
  }
  final Map<String, String> values = <String, String>{};
  for (final MapEntry<String, Object?> entry in decoded.entries) {
    final Object? value = entry.value;
    if (value is! String) {
      err.writeln('secretspec export value for ${entry.key} is not a string');
      return null;
    }
    values[entry.key] = value;
  }
  return values;
}

Future<bool> _restrictToOwner(String path, StringSink err) async {
  if (Platform.isWindows) {
    return true;
  }
  final ProcessResult chmod = await Process.run('chmod', <String>['600', path]);
  if (chmod.exitCode != 0) {
    err.writeln('chmod 600 failed for $path');
    return false;
  }
  return true;
}
