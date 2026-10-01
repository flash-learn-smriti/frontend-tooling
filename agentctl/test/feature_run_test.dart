import 'package:agentctl/src/orchestrator/github.dart';
import 'package:agentctl/src/orchestrator/stack.dart';
import 'package:test/test.dart';

import '_fake_github.dart';
import '_fixture.dart';

void main() {
  late Fixture f;
  late FakeGitHub gh;
  late List<int> ran;
  late List<String> said;

  Future<int> run({Map<int, int> codes = const {}}) => featureRun(
    f.ws,
    'topic',
    gh: gh,
    say: said.add,
    runChain: (n) async {
      ran.add(n);
      return codes[n] ?? 0;
    },
  );

  void pr(int chain, String state, {bool draft = false}) {
    final tag = chain.toString().padLeft(2, '0');
    gh.prs['feat-topic--$tag'] = PullRequest(
      chain,
      'https://pr/$chain',
      state,
      isDraft: draft,
    );
  }

  setUp(() async {
    f = await Fixture.create();
    gh = FakeGitHub();
    ran = [];
    said = [];
    for (final (n, name) in [(2, 'second'), (3, 'third')]) {
      f.write(
        'docs/specs/topic/chains/0$n-$name/0$n-01-c.md',
        stepFile(id: '0$n-01'),
      );
    }
  });
  tearDown(() => f.dispose());

  test(
    'runs every chain that is not ready or merged, in order (A15)',
    () async {
      expect(await run(), 0);
      expect(ran, [1, 2, 3]);
    },
  );

  test(
    'stops at the first failing chain and never starts the next (A15)',
    () async {
      expect(await run(codes: {2: 1}), 1);
      expect(ran, [1, 2]);
    },
  );

  test('re-running starts again at the first unfinished chain (A15)', () async {
    pr(1, 'MERGED');
    pr(2, 'OPEN', draft: true);
    expect(await run(), 0);
    expect(ran, [2, 3]);

    ran.clear();
    pr(2, 'OPEN');
    expect(await run(), 0);
    expect(ran, [3]);
  });

  test(
    'returns 0 and runs nothing when every chain is ready or merged (A16)',
    () async {
      pr(1, 'MERGED');
      pr(2, 'OPEN');
      pr(3, 'OPEN');
      expect(await run(), 0);
      expect(ran, isEmpty);
    },
  );

  test('stops at an unfinished human chain, naming it', () async {
    f.write(
      'docs/specs/topic/chains/02-second/02-01-c.md',
      stepFile(id: '02-01', extra: 'runner: human\n'),
    );
    expect(await run(), 1);
    expect(ran, [1]);
    expect(said, ['chain 02 is run by hand — finish it, then re-run']);
  });

  test('passes a restart code through unchanged', () async {
    expect(await run(codes: {1: 75}), 75);
    expect(ran, [1]);
  });
}
