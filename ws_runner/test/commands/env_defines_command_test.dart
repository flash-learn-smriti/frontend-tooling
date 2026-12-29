import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

class _RecordingHostFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return File(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return Directory(path);
  }
}

class EnvRunner implements ProcessRunner {
  EnvRunner({
    this.exitCode = 0,
    this.output = '{"A":"1","B":"x"}',
    this.missing = false,
    this.outputOverride,
  });

  final ProcessOutput? outputOverride;

  final int exitCode;
  final String output;
  final bool missing;
  final List<(String, List<String>, String)> calls =
      <(String, List<String>, String)>[];

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    calls.add((executable, arguments, workingDirectory));
    if (missing) {
      throw ProcessException(
        executable,
        arguments,
        'No such file or directory',
        2,
      );
    }
    return outputOverride ?? ProcessOutput(exitCode, output);
  }
}

void main() {
  late Directory tmp;
  late String root;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ws_env_defines_');
    root = tmp.path;
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  String target(String env) =>
      p.join(root, 'packages', 'core', 'env', '$env.json');

  Future<(int, EnvRunner, String, String)> go({
    String env = 'dev',
    EnvRunner? runner,
    HostConfig? host,
  }) async {
    final EnvRunner r = runner ?? EnvRunner();
    final StringBuffer out = StringBuffer();
    final StringBuffer err = StringBuffer();
    final int code = await runEnvDefines(
      EnvDefinesOptions(root: root, host: host ?? kFixtureHost, env: env),
      runner: r,
      out: out,
      err: err,
    );
    return (code, r, '$out', '$err');
  }

  test('runs secretspec export for the profile in the root with a reason '
      'and no provider flag', () async {
    final (_, EnvRunner r, _, _) = await go();
    expect(r.calls, hasLength(1));
    final (String exe, List<String> args, String dir) = r.calls.single;
    expect(exe, 'secretspec');
    expect(args, hasLength(7));
    expect(args.sublist(0, 6), <String>[
      'export',
      '-P',
      'dev',
      '--format',
      'json',
      '--reason',
    ]);
    expect(args[6], isNotEmpty);
    expect(args[6], contains('dev'));
    expect(args, isNot(contains('-p')));
    expect(args, isNot(contains('--provider')));
    expect(p.normalize(dir), p.normalize(root));
  });

  test('on success writes the JSON object to <out_dir>/<env>.json, creating '
      'the directory, and prints only its absolute path', () async {
    final (int code, _, String out, _) = await go();
    expect(code, 0);
    final File file = File(target('dev'));
    expect(file.existsSync(), isTrue);
    expect(jsonDecode(file.readAsStringSync()), <String, String>{
      'A': '1',
      'B': 'x',
    });
    final List<String> lines = LineSplitter.split(out).toList();
    expect(lines.map(p.normalize).toList(), <String>[p.normalize(file.path)]);
  });

  test('the written file is readable by its owner only (mode 0600)', () async {
    await go();
    final int mode = FileStat.statSync(target('dev')).mode & 511;
    expect(mode.toRadixString(8), '600');
  }, skip: Platform.isWindows ? 'POSIX file modes only' : false);

  test('a failing secretspec exits non-zero, writes nothing, and shows its '
      'output with the env-check hint', () async {
    final (int code, _, _, String err) = await go(
      runner: EnvRunner(
        exitCode: 1,
        output: 'error: required secret API_URL is not set',
      ),
    );
    expect(code, isNot(0));
    expect(File(target('dev')).existsSync(), isFalse);
    expect(err, contains('API_URL'));
    expect(err, contains('just env-check'));
  });

  test('stdout that is not a flat JSON object of strings exits non-zero and '
      'writes nothing', () async {
    for (final String bad in <String>[
      'not json',
      '["a"]',
      '{"A":1}',
      '{"A":{"B":"c"}}',
    ]) {
      final (int code, _, _, _) = await go(runner: EnvRunner(output: bad));
      expect(code, isNot(0), reason: bad);
      expect(File(target('dev')).existsSync(), isFalse, reason: bad);
    }
  });

  test('a missing secretspec binary exits non-zero and says to run mise '
      'install', () async {
    final (int code, _, _, String err) = await go(
      runner: EnvRunner(missing: true),
    );
    expect(code, isNot(0));
    expect(err, contains('secretspec'));
    expect(err, contains('mise install'));
    expect(File(target('dev')).existsSync(), isFalse);
  });

  test('a Windows shell reporting the binary as not found (exit 9009) says to '
      'run mise install', () async {
    final (int code, _, _, String err) = await go(
      runner: EnvRunner(
        exitCode: 9009,
        output: "'secretspec' is not recognized as a command",
      ),
    );
    expect(code, 1);
    expect(err, contains('mise install'));
  });

  test('an ENV that could leave out_dir or inject a flag is rejected before '
      'secretspec runs', () async {
    for (final String bad in <String>[
      '../x',
      'a/b',
      r'a\b',
      '',
      'dev\n',
      'a b',
      '..',
    ]) {
      final EnvRunner r = EnvRunner();
      final (int code, _, _, _) = await go(env: bad, runner: r);
      expect(code, 1, reason: bad);
      expect(r.calls, isEmpty, reason: bad);
    }
    expect(
      File(p.join(root, 'packages', 'core', 'x.json')).existsSync(),
      isFalse,
    );
  });

  test(
    'no secret value reaches stdout or stderr, whatever the failure',
    () async {
      const String secret = 'hunter2-SECRET';
      for (final String body in <String>[
        '{"A":"$secret"}',
        '{"A":"$secret",}',
        '{"A":"$secret","B":1}',
        '["$secret"]',
        '$secret not json',
      ]) {
        final (_, _, String out, String err) = await go(
          runner: EnvRunner(output: body),
        );
        expect(err, isNot(contains(secret)), reason: body);
        if (!body.startsWith('{"A":"$secret"}')) {
          expect(out, isNot(contains(secret)), reason: body);
        }
      }
      final (_, _, String out, _) = await go();
      expect(out, isNot(contains('"A"')));
    },
  );

  test('stderr noise next to the JSON on a runner that splits the streams '
      'does not break the parse', () async {
    final (int code, _, _, _) = await go(
      runner: EnvRunner(
        outputOverride: const ProcessOutput(
          0,
          'warn: x\n{"A":"1"}',
          stdout: '{"A":"1"}',
        ),
      ),
    );
    expect(code, 0);
    expect(jsonDecode(File(target('dev')).readAsStringSync()), <String, String>{
      'A': '1',
    });
  });

  test('an existing file with looser permissions is tightened to 0600 and '
      'overwritten', () async {
    File(target('dev'))
      ..createSync(recursive: true)
      ..writeAsStringSync('old');
    Process.runSync('chmod', <String>['644', target('dev')]);
    final (int code, _, _, _) = await go();
    expect(code, 0);
    expect(
      (FileStat.statSync(target('dev')).mode & 511).toRadixString(8),
      '600',
    );
    expect(File(target('dev')).readAsStringSync(), isNot('old'));
  }, skip: Platform.isWindows ? 'POSIX file modes only' : false);

  test('a tooling.yaml without a secrets section exits non-zero and says '
      'so without running secretspec', () async {
    final EnvRunner r = EnvRunner();
    final (int code, _, _, String err) = await go(
      runner: r,
      host: HostConfig.parse('', root: root),
    );
    expect(code, isNot(0));
    expect(err, contains('tooling.yaml has no secrets section'));
    expect(r.calls, isEmpty);
  });

  test('the ws CLI dispatches env-defines --env and reports the missing '
      'secrets section', () {
    final ProcessResult r = Process.runSync(
      Platform.resolvedExecutable,
      <String>[
        'run',
        'bin/ws.dart',
        '--root',
        root,
        'env-defines',
        '--env',
        'dev',
      ],
      workingDirectory: Directory.current.path,
    );
    final String text = '${r.stdout}${r.stderr}';
    expect(r.exitCode, 1, reason: text);
    expect(text, contains('tooling.yaml has no secrets section'));
  });

  test(
    'each bad export names its own failure on stderr and writes nothing',
    () async {
      final Map<String, String> expected = <String, String>{
        'not json': 'secretspec export did not print JSON\n',
        '["a"]': 'secretspec export did not print a JSON object\n',
        '{"A":1}': 'secretspec export value for A is not a string\n',
      };
      for (final MapEntry<String, String> bad in expected.entries) {
        final (int code, _, _, String err) = await go(
          runner: EnvRunner(output: bad.key),
        );
        expect(code, 1, reason: bad.key);
        expect(err, bad.value, reason: bad.key);
        expect(File(target('dev')).existsSync(), isFalse, reason: bad.key);
      }
    },
  );

  test('an export of an empty object writes {} and prints its path', () async {
    final (int code, _, String out, String err) = await go(
      runner: EnvRunner(output: '{}'),
    );
    expect(code, 0);
    expect(err, isEmpty);
    expect(File(target('dev')).readAsStringSync(), '{}');
    expect(out, '${p.normalize(p.absolute(target('dev')))}\n');
  }, skip: Platform.isWindows ? 'POSIX file modes only' : false);

  test(
    'a failing export prints its output then the exact env-check hint',
    () async {
      final (int code, _, _, String err) = await go(
        runner: EnvRunner(exitCode: 1, output: 'error: X\n'),
      );
      expect(code, 1);
      expect(
        err,
        'error: X\n'
        'secretspec export failed (exit 1); fix the keys it names, then run '
        '`just env-check` to see what is missing\n',
      );
    },
  );

  test('writes the output file through the injected HostFiles', () async {
    final _RecordingHostFiles recorder = _RecordingHostFiles();
    final int code = await runEnvDefines(
      EnvDefinesOptions(root: root, host: kFixtureHost, env: 'dev'),
      runner: EnvRunner(),
      out: StringBuffer(),
      err: StringBuffer(),
      files: recorder,
    );
    expect(code, 0);
    expect(recorder.paths, contains(target('dev')));
    expect(File(target('dev')).existsSync(), isTrue);
  }, skip: Platform.isWindows ? 'POSIX file modes only' : false);

  test('the secretspec reason names the ENV exactly', () async {
    final EnvRunner r = EnvRunner();
    await go(runner: r);
    expect(r.calls.single.$2.last, 'ws env-defines: dart-defines for ENV=dev');
  });
}
