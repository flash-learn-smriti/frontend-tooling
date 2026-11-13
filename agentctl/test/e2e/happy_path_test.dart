import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:test/test.dart';

import '../_fixture.dart';
import '../support/chain_run_harness.dart';
import '../support/fake_github.dart';
import '../support/fake_runner.dart';

void main() {
  late Fixture f;
  late Directory origin;
  late StatePaths paths;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
      files: const IoFileStore(),
    );
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  test('a strict step with goldens commits red, green, snap, polish and done, '
      'passes the chain gate and both reviews, and the wrap-up marks the PR '
      'ready (A19)', () async {
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile(
        id: '01-01',
        extra: 'goldens: [packages/demo/test/goldens/tile_golden_test.dart]\n',
      ),
    );
    await f.git(['commit', '-qam', 'goldens']);
    await f.git(['push', '-q', 'origin', 'feat-topic']);
    final github = FakeGitHub();
    final gates = FakeGates();
    final code = await chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: gates,
      gh: github,
    ).run();
    expect(code, 0);
    final commits = await chainCommits(f);
    expect(
      [
        for (final c in commits)
          if (c.step == '01-01') c.phase,
      ],
      ['red', 'green', 'snap', 'polish', 'done'],
    );
    expect(
      [
        for (final c in commits)
          if (c.step == null) c.phase,
      ],
      ['start', 'chain-gate', 'review', 'review', 'wrapup'],
    );
    expect(gates.calls, contains('snap topic 01-01'));
    expect(github.events, contains('ready 1'));
  });
}
