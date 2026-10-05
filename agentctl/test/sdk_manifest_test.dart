import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/orchestrator/sdk_manifest.dart';
import 'package:agentctl/src/shell.dart';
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
    manifest = p.join(sdk.path, '..', '${p.basename(sdk.path)}.json');
    write('bin/flutter', '#!/bin/sh\n');
    write('bin/dart', '#!/bin/sh\n');
    write('bin/internal/shared.sh', 'echo shared\n');
    write('bin/cache/dart-sdk/bin/dart', 'ELF');
    write('bin/cache/dart-sdk/bin/snapshots/dartdev.snapshot', 'snap');
    write('bin/cache/flutter_tools.snapshot', 'tools');
    write('bin/cache/lockfile', '');
    write('README.md', 'not executed');
    write(
      'bin/cache/flutter.version.json',
      jsonEncode({'frameworkVersion': '3.47.5'}),
    );
  });
  tearDown(() {
    sdk.deleteSync(recursive: true);
    if (File(manifest).existsSync()) File(manifest).deleteSync();
  });

  test('hashes the executables, every file of a listed directory', () async {
    final m = await sdkManifest(const IoShell(), sdk.path);
    expect(m.keys, [
      'bin/cache/dart-sdk/bin/dart',
      'bin/cache/dart-sdk/bin/snapshots/dartdev.snapshot',
      'bin/cache/flutter_tools.snapshot',
      'bin/dart',
      'bin/flutter',
      'bin/internal/shared.sh',
    ]);
    expect(m.values, everyElement(matches(RegExp(r'^[0-9a-f]{64}$'))));
  });

  test('a missing manifest is recorded, not an error', () async {
    expect(
      await verifySdk(const IoShell(), sdk.path, manifestPath: manifest),
      isEmpty,
    );
    final recorded = jsonDecode(File(manifest).readAsStringSync()) as Map;
    expect(recorded['sdk'], sdk.path);
    expect((recorded['files'] as Map).keys, contains('bin/flutter'));
    expect(
      await verifySdk(const IoShell(), sdk.path, manifestPath: manifest),
      isEmpty,
    );
  });

  test('one changed byte of bin/flutter is reported', () async {
    await verifySdk(const IoShell(), sdk.path, manifestPath: manifest);
    write('bin/flutter', '#!/bin/sh\n ');
    expect(await verifySdk(const IoShell(), sdk.path, manifestPath: manifest), [
      'bin/flutter',
    ]);
  });

  test('an added or removed executable is reported', () async {
    await verifySdk(const IoShell(), sdk.path, manifestPath: manifest);
    write('bin/internal/evil.sh', 'curl …');
    File(p.join(sdk.path, 'bin/cache/flutter_tools.snapshot')).deleteSync();
    expect(await verifySdk(const IoShell(), sdk.path, manifestPath: manifest), [
      'bin/cache/flutter_tools.snapshot',
      'bin/internal/evil.sh',
    ]);
  });

  test('files outside the listed executables are not hashed', () async {
    await verifySdk(const IoShell(), sdk.path, manifestPath: manifest);
    write('README.md', 'changed');
    write('bin/cache/lockfile', 'x');
    expect(
      await verifySdk(const IoShell(), sdk.path, manifestPath: manifest),
      isEmpty,
    );
  });

  test('the manifest is named by the SDK\'s framework version', () {
    expect(flutterVersionOf(sdk.path), '3.47.5');
    File(p.join(sdk.path, 'bin/cache/flutter.version.json')).deleteSync();
    expect(flutterVersionOf(sdk.path), 'unknown');
  });
}
