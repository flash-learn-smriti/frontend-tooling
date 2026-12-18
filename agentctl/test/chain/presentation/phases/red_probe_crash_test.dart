import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/chain/presentation/phases/red_probe.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/cp_tree_copier.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/ladder_harness.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const AgentOutcome _kCrash = AgentOutcome(
  sessionId: 's',
  isError: true,
  subtype: 'crash',
);

void main() {
  late Fixture f;
  late RunUnit u;
  late Step step;
  late MockAgentRunner runner;
  late List<AgentSpec> specs;
  late List<bool> settingsExisted;

  setUpAll(() {
    registerFallbackValue(ladderSpec('fallback', 'p'));
  });

  setUp(() async {
    f = await Fixture.create()
      ..write('packages/demo/test/answer_01_01_test.dart', 'void main() {}\n');
    final Plan plan = Plan.load(f.ws, 'topic');
    step = plan.step('01-01');
    u = RunUnit(plan: plan);
    specs = <AgentSpec>[];
    settingsExisted = <bool>[];
    runner = MockAgentRunner();
    when(() => runner.run(any())).thenAnswer((Invocation inv) async {
      final AgentSpec spec = inv.positionalArguments.first as AgentSpec;
      specs.add(spec);
      settingsExisted.add(File(spec.settingsFile).existsSync());
      return right(_kCrash);
    });
  });

  tearDown(() => f.dispose());

  RedProbe probe() => RedProbe(
    ctx: u.ctx,
    store: u.store,
    ws: f.ws,
    runnerFor: ({
      required String worktree,
      required Map<String, String> baseEnv,
      required String Function(String) transcriptPath,
      void Function(String)? log,
    }) => runner,
    ledger: u.ledger,
    git: gitFor(f.ws),
    copier: CpTreeCopier(f.ws.shell, f.ws.files),
  );

  List<Map<String, Object?>> warnings() => <Map<String, Object?>>[
    for (final String line in const LineSplitter().convert(
      u.files.read(u.paths.ledger('01')).fold((_) => '', (String s) => s),
    ))
      if ((jsonDecode(line) as Map<String, Object?>)['kind'] == 'warning')
        jsonDecode(line) as Map<String, Object?>,
  ];

  test('the settings file the prober launches with exists when it '
      'launches (G1)', () async {
    await probe().run(step);

    expect(specs, hasLength(1));
    expect(settingsExisted.single, isTrue, reason: specs.single.settingsFile);
  });

  test('a crashed prober is skipped: no wrong reasons and a warning ledger '
      'row names the probe key (G1)', () async {
    final List<Map<String, String>> wrong = await probe().run(step);

    expect(wrong, isEmpty);
    final List<Map<String, Object?>> rows = warnings();
    expect(rows, hasLength(1));
    expect(rows.single['where'], '01-01/probe');
    expect('${rows.single['message']}', contains('crash'));
  });

  test('a second probe crash in the same chain halts with a reason that '
      'names the probe and the crashes (G1)', () async {
    final RedProbe p = probe();
    await p.run(step);

    await expectLater(
      p.run(step),
      throwsA(
        isA<Halt>()
            .having((Halt h) => h.where, 'where', '01-01/probe')
            .having((Halt h) => h.reason, 'reason', contains('probe'))
            .having((Halt h) => h.reason, 'reason', contains('crash')),
      ),
    );
    expect(warnings(), hasLength(2));
  });
}
