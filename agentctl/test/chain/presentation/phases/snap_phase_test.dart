import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:fpdart/fpdart.dart' show Either, Unit;
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';
import '../../../support/function_clock.dart';

void main() {
  late Fixture f;
  late Directory origin;
  late StatePaths paths;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
    );
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  group('a step that declares goldens', () {
    setUp(() async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(
          id: '01-01',
          extra:
              'goldens: [packages/demo/test/goldens/tile_golden_test.dart]\n',
        ),
      );
      await f.git(['commit', '-qam', 'goldens']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
    });

    test('gets a snap commit between green and polish', () async {
      final gates = FakeGates();
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(code, 0);
      final phases = [
        for (final c in await chainCommits(f))
          if (c.step == '01-01') c.phase,
      ];
      expect(phases, ['red', 'green', 'snap', 'polish', 'done']);
      expect(gates.calls, contains('snap topic 01-01'));
      expect(gates.calls, isNot(contains('snap topic 01-02')));
      expect(gates.calls, contains('bench topic'));
    });

    test('halts when a golden image changes outside snap', () async {
      final gh = FakeGitHub();
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) {
          if (spec.role == 'implementer') {
            f.write('packages/demo/test/goldens/linux/tile.png', 'forced');
          }
          return defaultAgent(f, spec);
        }),
        gates: FakeGates(),
        gh: gh,
      ).run();
      expect(code, 1);
      expect(gh.events, contains('labels [agent:halted]'));
      expect(
        (await chainCommits(f)).map((c) => c.phase),
        isNot(contains('green')),
      );
    });

    test('the in-progress and halt records go through ws.files', () async {
      final spy = _SpyFileStore();
      final ws = Workspace(f.dir.path, f.ws.shell, files: spy);
      final clock = FunctionClock(DateTime.now, (_) async {});
      final run = chainRun(
        f,
        paths,
        runner: FakeRunner((spec) {
          if (spec.role == 'implementer') {
            f.write('packages/demo/test/goldens/linux/tile.png', 'forced');
          }
          return defaultAgent(f, spec);
        }),
        gates: FakeGates(),
        gh: FakeGitHub(),
        ws: ws,
        clock: clock,
      );
      expect(await run.run(), 1);
      expect(spy.writes, contains(paths.inProgress));
      expect(spy.writes, contains(paths.halt('01')));
    });
  });
}

/// Records the paths written through [writeAtomic].
class _SpyFileStore extends IoFileStore {
  _SpyFileStore();

  final writes = <String>[];

  @override
  Either<Failure, Unit> writeAtomic(String path, String text) {
    writes.add(path);
    return super.writeAtomic(path, text);
  }
}
