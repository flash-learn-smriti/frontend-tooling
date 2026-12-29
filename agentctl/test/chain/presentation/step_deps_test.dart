import 'dart:io';
import 'dart:typed_data';

import 'package:agentctl/src/chain/presentation/step_deps.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart' as fx;
import '../../support/recording_shell.dart';

const String _kPlan3 =
    '---\nformat: 3\n---\n'
    '| # | Topic | Decision |\n| --- | --- | --- |\n| D1 | x | y |\n\n'
    '## Versions\n\n| Package | From | To | Step |\n| --- | --- | --- | --- |\n'
    '| demo | 0.1.0 | 0.2.0 | 01-01 |\n';

void main() {
  late fx.Fixture f;
  late RecordingShell shell;
  late Workspace ws;

  void writeSteps({
    String extra01 = 'version: 0.2.0\n',
    String runner = 'human',
  }) {
    f
      ..write('docs/specs/topic/plan.md', _kPlan3)
      ..write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        fx.stepFile(id: '01-01', extra: '$extra01${_runner(runner)}'),
      )
      ..write(
        'docs/specs/topic/chains/01-first/01-02-b.md',
        fx.stepFile(id: '01-02', extra: _runner('human')),
      );
  }

  Future<void> commitAll() async {
    await f.git(<String>['add', '-A']);
    await f.git(<String>['commit', '-qm', 'declare']);
  }

  Future<GateResult> run(String id) => stepDeps(
    ws,
    'topic',
    id,
    repoFor: fx.repoFor,
    host: const MapHostEnvironment(<String, String>{'PATH': '/usr/bin:/bin'}),
    clock: const SystemClock(),
    sdk: '/sdk',
  );

  Future<String> head() => f.git(<String>['rev-parse', 'HEAD']);

  setUp(() async {
    f = await fx.Fixture.create();
    shell = RecordingShell(passThrough: (String exe, _) => exe == 'git');
    ws = Workspace(f.dir.path, shell, files: const IoFileStore());
    f
      ..write('.gitignore', '.dart_tool/\n')
      ..write(
        'tool/agentctl/templates/commit.md',
        File('templates/commit.md').readAsStringSync(),
      )
      ..write('.dart_tool/hooks_runner/shared/sqlite3/download-1/lib.so', '');
  });
  tearDown(() => f.dispose());

  test("applies a human step's version and commits it with the deps trailers "
      '(A18)', () async {
    writeSteps();
    await commitAll();
    final String before = await head();

    final GateResult r = await run('01-01');

    expect(r.ok, isTrue, reason: r.summary);
    expect(r.summary, 'applied deps: and version: of 01-01');
    expect(await head(), isNot(before));
    expect(
      File(f.ws.abs('packages/demo/pubspec.yaml')).readAsStringSync(),
      contains('version: 0.2.0'),
    );
    final String message = await f.git(<String>['log', '-1', '--format=%B']);
    expect(message, contains('Agent-Topic: topic'));
    expect(message, contains('Agent-Chain: 01'));
    expect(message, contains('Agent-Step: 01-01'));
    expect(message, contains('Agent-Phase: deps'));
  });

  test(
    'a second run reports it already applied and commits nothing (A18)',
    () async {
      writeSteps();
      await commitAll();
      expect((await run('01-01')).ok, isTrue);
      final String applied = await head();

      final GateResult r = await run('01-01');

      expect(r.ok, isTrue);
      expect(r.summary, 'deps: and version: of 01-01 are already applied');
      expect(await head(), applied);
    },
  );

  test('a step with neither key reports nothing to apply (A18)', () async {
    writeSteps();
    await commitAll();
    final String before = await head();

    final GateResult r = await run('01-02');

    expect(r.ok, isTrue);
    expect(r.summary, '01-02 declares neither deps: nor version:');
    expect(await head(), before);
  });

  test('refuses an agent step (A18)', () async {
    writeSteps(runner: 'agent');
    await commitAll();
    final String before = await head();

    await expectLater(
      run('01-01'),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          "step-deps applies human steps; run-chain applies 01-01's",
        ),
      ),
    );
    expect(await head(), before);
  });

  test('a version-solving failure is not ok with a plan-defect summary, '
      'leaving pubspec and HEAD (A7)', () async {
    writeSteps(extra01: 'deps: {upgrade: ["collection:^1.19.0"]}\n');
    f.write(
      'packages/demo/pubspec.yaml',
      'name: demo\nversion: 0.1.0\ndependencies:\n  collection: ^1.18.0\n',
    );
    await commitAll();
    final String before = await head();
    final File pubspec = File(f.ws.abs('packages/demo/pubspec.yaml'));
    final Uint8List bytes = pubspec.readAsBytesSync();
    shell.onCall(
      (String exe, List<String> args) =>
          args.contains('pub') && args.contains('add'),
      (_) {
        pubspec.writeAsStringSync('name: demo\nversion: 0.1.0\ngarbage: 1\n');
        return const ProcResult(1, '', 'version solving failed');
      },
    );

    final GateResult r = await run('01-01');

    expect(r.ok, isFalse);
    expect(
      r.summary,
      'plan defect: deps: of 01-01 do not resolve with the workspace',
    );
    expect(
      r.data['tail'],
      contains('version solving failed (a plan defect, not an outage)'),
    );
    expect(pubspec.readAsBytesSync(), bytes);
    expect(await head(), before);
  });

  test('any other failing pub add keeps the pubspec untouched and '
      'the could-not-be-applied summary (A7)', () async {
    writeSteps(extra01: 'deps: {add: ["collection:^1.19.0"]}\n');
    await commitAll();
    final String before = await head();
    final File pubspec = File(f.ws.abs('packages/demo/pubspec.yaml'));
    final Uint8List bytes = pubspec.readAsBytesSync();
    shell.onCall(
      (String exe, List<String> args) =>
          args.contains('pub') && args.contains('add'),
      (_) {
        pubspec.writeAsStringSync('name: demo\nversion: 0.1.0\ngarbage: 1\n');
        return const ProcResult(
          1,
          '',
          'Could not find package nope at https://pub.dev',
        );
      },
    );

    final GateResult r = await run('01-01');

    expect(r.ok, isFalse);
    expect(r.summary, 'deps: and version: of 01-01 could not be applied');
    expect(pubspec.readAsBytesSync(), bytes);
    expect(await head(), before);
  });

  test("applies a human step's upgrade: and commits it with the deps "
      'trailers (A7)', () async {
    writeSteps(extra01: 'deps: {upgrade: ["collection:^1.19.0"]}\n');
    f.write(
      'packages/demo/pubspec.yaml',
      'name: demo\nversion: 0.1.0\ndependencies:\n  collection: ^1.18.0\n',
    );
    await commitAll();
    final String before = await head();

    final GateResult r = await run('01-01');

    expect(r.ok, isTrue, reason: r.summary);
    expect(await head(), isNot(before));
    final String message = await f.git(<String>['log', '-1', '--format=%B']);
    expect(message, contains('Agent-Step: 01-01'));
    expect(message, contains('Agent-Phase: deps'));
  });
}

String _runner(String runner) => 'runner: $runner\n';
