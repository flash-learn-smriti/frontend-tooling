import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_host_environment.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/domain/sdk_manifest.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory sdk;
  late String manifest;

  void write(String rel, String content) => (File(
    p.join(sdk.path, rel),
  )..parent.createSync(recursive: true)).writeAsStringSync(content);

  setUp(() {
    sdk = Directory.systemTemp.createTempSync('agentctl_sdk_');
    manifest = p.join(sdk.parent.path, '${p.basename(sdk.path)}.json');
    write('bin/flutter', '#!/usr/bin/env zsh\n');
    write('bin/dart', '#!/usr/bin/env zsh\n');
    write('bin/internal/shared.sh', 'echo shared\n');
    write('bin/cache/dart-sdk/bin/dart', 'ELF');
    write('bin/cache/dart-sdk/bin/snapshots/dartdev.snapshot', 'snap');
    write('bin/cache/flutter_tools.snapshot', 'tools');
    write('bin/cache/lockfile', '');
    write('README.md', 'not executed');
    write(
      'bin/cache/flutter.version.json',
      jsonEncode(<String, String>{'frameworkVersion': '3.47.5'}),
    );
  });
  tearDown(() {
    sdk.deleteSync(recursive: true);
    if (File(manifest).existsSync()) {
      File(manifest).deleteSync();
    }
  });

  test('hashes the executables, every file of a listed directory', () async {
    final Map<String, String> m = await sdkManifest(
      const IoShell(),
      sdk.path,
      files: const IoFileStore(),
    );
    expect(m.keys, <String>[
      'bin/cache/dart-sdk/bin/dart',
      'bin/cache/dart-sdk/bin/snapshots/dartdev.snapshot',
      'bin/cache/flutter_tools.snapshot',
      'bin/dart',
      'bin/flutter',
      'bin/internal/shared.sh',
    ]);
    expect(m.values, everyElement(matches(RegExp(r'^[0-9a-f]{64}$'))));
  });

  Future<List<String>> verify() => verifySdk(
    const IoShell(),
    sdk.path,
    manifestPath: manifest,
    host: const MapHostEnvironment(<String, String>{}),
    files: const IoFileStore(),
  );

  test('a missing manifest is recorded, not an error', () async {
    expect(await verify(), isEmpty);
    final Map<dynamic, dynamic> recorded =
        jsonDecode(File(manifest).readAsStringSync()) as Map<dynamic, dynamic>;
    expect(recorded['sdk'], sdk.path);
    expect(
      (recorded['files'] as Map<dynamic, dynamic>).keys,
      contains('bin/flutter'),
    );
    expect(await verify(), isEmpty);
  });

  test('one changed byte of bin/flutter is reported', () async {
    await verify();
    write('bin/flutter', '#!/usr/bin/env zsh\n ');
    expect(await verify(), <String>['bin/flutter']);
  });

  test('an added or removed executable is reported', () async {
    await verify();
    write('bin/internal/evil.sh', 'curl …');
    File(p.join(sdk.path, 'bin/cache/flutter_tools.snapshot')).deleteSync();
    expect(await verify(), <String>[
      'bin/cache/flutter_tools.snapshot',
      'bin/internal/evil.sh',
    ]);
  });

  test('files outside the listed executables are not hashed', () async {
    await verify();
    write('README.md', 'changed');
    write('bin/cache/lockfile', 'x');
    expect(await verify(), isEmpty);
  });

  test("the manifest is named by the SDK's framework version", () {
    expect(flutterVersionOf(sdk.path, files: const IoFileStore()), '3.47.5');
    File(p.join(sdk.path, 'bin/cache/flutter.version.json')).deleteSync();
    expect(flutterVersionOf(sdk.path, files: const IoFileStore()), 'unknown');
  });
}
