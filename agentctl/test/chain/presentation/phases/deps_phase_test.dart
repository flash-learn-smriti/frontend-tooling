import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';
import '../../../support/recording_shell.dart';

const _plan3 =
    '---\nformat: 3\n---\n'
    '| # | Topic | Decision |\n| --- | --- | --- |\n| D1 | x | y |\n\n'
    '## Versions\n\n| Package | From | To | Step |\n| --- | --- | --- | --- |\n'
    '| demo | 0.1.0 | 0.2.0 | 01-01 |\n';

void main() {
  late Fixture f;
  late Directory origin;
  late StatePaths paths;
  late RecordingShell shell;
  late FakeGates gates;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
    );
    shell = RecordingShell(
      passThrough: (exe, args) => !(args.isNotEmpty && args.first == 'pub'),
    );
    gates = FakeGates();
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  Future<void> declareDeps() async {
    f.write('docs/specs/topic/plan.md', _plan3);
    f.write(
      'packages/demo/pubspec.yaml',
      'name: demo\nversion: 0.1.0\ndependencies:\n  equatable: ^2.0.0\n'
          '$flutterPackageDeps',
    );
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile(
        id: '01-01',
        extra:
            'version: 0.2.0\n'
            'deps: {add: ["collection:^1.19.0"], remove: [equatable]}\n',
      ),
    );
    await f.git(['commit', '-qam', 'declare deps']);
    await f.git(['push', '-q', 'origin', 'feat-topic']);
  }

  Future<int> run({Future<void> Function()? resolve}) => chainRun(
    f,
    paths,
    runner: FakeRunner((spec) => defaultAgent(f, spec)),
    gates: gates,
    gh: FakeGitHub(),
    ws: Workspace(f.dir.path, shell),
    resolveDependencies: resolve,
  ).run();

  Future<List<String?>> phasesOf(String step) async => [
    for (final c in await chainCommits(f))
      if (c.step == step) c.phase,
  ];

  bool isPubAdd(String exe, List<String> args) =>
      args.length > 1 && args[0] == 'pub' && args[1] == 'add';

  test("commits the step's deps and version as Agent-Phase deps before red (A1, A3)", () async {
    await declareDeps();
    shell.onCall(isPubAdd, (_) {
      f.write('pubspec.lock', '# resolved\n');
      return const ProcResult(0, '', '');
    });
    expect(await run(), 0);
    expect(await phasesOf('01-01'), ['deps', 'red', 'green', 'polish', 'done']);
    final deps = (await chainCommits(f)).firstWhere((c) => c.phase == 'deps');
    final changed = (await f.git([
      'show',
      '--name-only',
      '--format=',
      deps.sha,
    ])).trim().split('\n')..sort();
    expect(changed, ['packages/demo/pubspec.yaml', 'pubspec.lock']);
    expect([
      for (final c in shell.calls) c.$2.take(2).join(' '),
    ], containsAllInOrder(['pub remove', 'pub add']));
    expect(
      await f.git(['show', '${deps.sha}:packages/demo/pubspec.yaml']),
      contains('version: 0.2.0'),
    );
  });

  test(
    'resolves dependencies after applying them and before the commit (A1)',
    () async {
      await declareDeps();
      final events = <String>[];
      shell.onCall(isPubAdd, (_) {
        events.add('pub add');
        return const ProcResult(0, '', '');
      });
      final depsCommitsAtResolve = <int>[];
      expect(
        await run(
          resolve: () async {
            events.add('resolve');
            depsCommitsAtResolve.add(
              (await chainCommits(f)).where((c) => c.phase == 'deps').length,
            );
          },
        ),
        0,
      );
      // Preflight resolves first; the deps phase resolves right after pub add.
      final afterAdd = events.indexOf('pub add') + 1;
      expect(events.skip(afterAdd).first, 'resolve');
      expect(depsCommitsAtResolve[afterAdd - 1], 0);
    },
  );

  test('a step with neither key gets no deps commit (A4)', () async {
    expect(await run(), 0);
    expect(await phasesOf('01-01'), ['red', 'green', 'polish', 'done']);
    expect(shell.calls.where((c) => c.$2.first == 'pub'), isEmpty);
  });

  test('a failing pub add halts the step at deps with pub\'s output, no red and no override (A6)', () async {
    await declareDeps();
    shell.on(isPubAdd, const ProcResult(1, '', 'version solving failed'));
    final gh = FakeGitHub();
    final code = await chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: gates,
      gh: gh,
      ws: Workspace(f.dir.path, shell),
    ).run();
    expect(code, 1);
    expect(gh.events, contains('labels [agent:halted]'));
    expect(await phasesOf('01-01'), isNot(contains('red')));
    final halt = jsonDecode(
      File(paths.halt('01')).readAsStringSync(),
    ) as Map<String, Object?>;
    expect(halt['overridable'], isFalse);
    expect(jsonEncode(halt), contains('version solving failed'));
  });

  test(
    'a step whose deps commit exists runs no pub on a resumed run (A5)',
    () async {
      await declareDeps();
      await f.git(['switch', '-q', '-c', 'feat-topic--01']);
      await f.git([
        'commit',
        '-q',
        '--allow-empty',
        '-m',
        'build: 01-01 deps and version',
        '-m',
        'Agent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\n'
            'Agent-Phase: deps',
      ]);
      expect(await run(), 0);
      expect(shell.calls.where((c) => c.$2.first == 'pub'), isEmpty);
      expect(await phasesOf('01-01'), [
        'deps',
        'red',
        'green',
        'polish',
        'done',
      ]);
    },
  );
}
