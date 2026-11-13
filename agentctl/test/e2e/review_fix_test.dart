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

  test('a confirmed review finding is posted, fixed by one fixer run in a '
      'review-fix commit, the chain gate runs again, and the PR is ready '
      '(A21)', () async {
    var reviewed = false;
    final runner = FakeRunner((spec) {
      if (spec.role == 'quality-reviewer' && !reviewed) {
        reviewed = true;
        return result(spec, {
          'findings': [
            {
              'title': 'off by one',
              'file': 'packages/demo/lib/demo.dart',
              'line': 1,
              'category': 'correctness',
              'package': 'packages/demo',
              'body': 'b',
              'spec_ref': '',
            },
          ],
        });
      }
      if (spec.role == 'skeptic') return verdicts(spec);
      return defaultAgent(f, spec);
    });
    final github = FakeGitHub();
    final gates = FakeGates();
    expect(
      await chainRun(f, paths, runner: runner, gates: gates, gh: github).run(),
      0,
    );
    expect(runner.calls.where((s) => s.role == 'fixer'), hasLength(1));
    expect(
      [
        for (final c in await chainCommits(f))
          if (c.phase == 'review-fix') c.finding,
      ],
      ['Q1'],
    );
    expect(gates.calls.where((c) => c.startsWith('chain-gate ')), hasLength(2));
    expect(github.events, contains('review 1'));
    expect(github.events, contains('ready 1'));
  });
}
