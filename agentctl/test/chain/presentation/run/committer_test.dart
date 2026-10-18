import 'dart:io';

import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/secrets.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';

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

  test('a clean run commits every phase boundary with trailers', () async {
    final gh = FakeGitHub();
    final gates = FakeGates();
    final code = await chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: gates,
      gh: gh,
    ).run();
    expect(code, 0);
    final phases = [
      for (final c in await chainCommits(f)) '${c.step ?? '-'}/${c.phase}',
    ];
    expect(phases, [
      '-/start',
      '01-01/red',
      '01-01/green',
      '01-01/polish',
      '01-01/done',
      '01-02/red',
      '01-02/green',
      '01-02/polish',
      '01-02/done',
      '-/chain-gate',
      '-/review',
      '-/review',
      '-/wrapup',
    ]);
    expect(
      await f.git(['rev-parse', '--abbrev-ref', 'HEAD']),
      'feat-topic--01',
    );
    expect(
      await f.git(['rev-parse', 'HEAD']),
      await f.git(['rev-parse', 'origin/feat-topic--01']),
      reason: 'every boundary is pushed',
    );
    expect(gh.events, containsAll(['createPr feat-topic--01', 'ready 1']));
    expect(gates.calls.first, 'red topic 01-01');
    expect(File(paths.inProgress).existsSync(), isFalse);
    expect(
      f.ws.read('docs/specs/topic/requirements.md'),
      allOf(
        contains('Ready for review'),
        startsWith('---\nstatus: In progress\n'),
      ),
    );
  });

  group('the secret scan', () {
    const secret = 'phc_FAKE0000apikey00000';
    setUp(
      () => f.write('packages/core/env/.env.dev', 'POSTHOG_API_KEY=$secret\n'),
    );

    test('a secret an agent wrote into a test halts the phase commit '
        'without a report that carries it', () async {
      final gh = FakeGitHub();
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        log: log,
        runner: FakeRunner((spec) {
          final r = defaultAgent(f, spec);
          if (spec.role == 'test-writer') {
            f.write(
              'packages/demo/test/leak_test.dart',
              "const k = '$secret';\n",
            );
          }
          return r;
        }),
        gates: FakeGates(),
        gh: gh,
      ).run();
      expect(code, 1);
      expect(gh.events, contains('labels [agent:halted]'));
      expect(
        (await chainCommits(f)).map((c) => c.phase),
        isNot(contains('red')),
      );
      expect(await f.git(['diff', '--cached', '--name-only']), isEmpty);
      final reports = [
        ...gh.posted,
        ...log,
        File(paths.ledger('01')).readAsStringSync(),
      ].join('\n');
      expect(reports, contains('POSTHOG_API_KEY'));
      expect(reports, contains('packages/demo/test/leak_test.dart'));
      expect(reports, isNot(contains(secret)));
    });

    test('a finding that carries a secret is posted redacted and '
        'recorded', () async {
      var reviewed = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'spec-reviewer' && !reviewed) {
          reviewed = true;
          return result(spec, {
            'findings': [
              {
                'title': 'leaks',
                'file': 'packages/demo/lib/demo.dart',
                'line': 1,
                'category': 'correctness',
                'package': 'packages/demo',
                'body': 'the value is $secret',
                'spec_ref': 'A1',
              },
            ],
          });
        }
        if (spec.role == 'skeptic') {
          return verdicts(spec);
        }
        return defaultAgent(f, spec);
      });
      final inner = FakeGitHub();
      final gh = RedactingGitHub(
        inner,
        SecretSet.load(f.ws, environment: const {}),
        Ledger(paths.ledger('01')),
      );
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: gh,
        ).run(),
        0,
      );
      final text = inner.posted.join('\n');
      expect(text, contains('[redacted:POSTHOG_API_KEY]'));
      expect(text, isNot(contains(secret)));
      final redacted = Ledger(paths.ledger('01'))
          .read()
          .where((r) => r['kind'] == 'redacted');
      expect(redacted, isNotEmpty);
      expect(redacted.first['names'], ['POSTHOG_API_KEY']);
    });
  });
}
