import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/presentation/review/skeptic.dart';
import 'package:mocktail/mocktail.dart';

import 'mocks.dart';
import 'run_unit.dart';

final RegExp _kIdPattern = RegExp('"id": "([^"]+)"');

List<String?> briefIds(String brief) =>
    _kIdPattern.allMatches(brief).map((RegExpMatch m) => m.group(1)).toList();

Finding skepticFinding(
  String id, {
  String source = '',
  bool challenged = false,
}) => Finding(
  id: id,
  data: <String, Object?>{'title': 'title $id', 'category': 'correctness'},
  source: source,
  challenged: challenged,
);

class SkepticUnit {
  SkepticUnit({Budgets budgets = const Budgets()})
    : unit = RunUnit(budgets: budgets) {
    when(committer.chainBase).thenAnswer((_) async => 'base');
    when(
      () => diffs.unitDiff(any(), any(), any()),
    ).thenAnswer((Invocation i) async => 'diff of ${i.positionalArguments[1]}');
    skeptic = Skeptic(
      ctx: unit.ctx,
      store: unit.store,
      ws: unit.ws,
      ledger: unit.ledger,
      agents: agents,
      diffs: diffs,
      committer: committer,
    );
  }

  final RunUnit unit;
  final MockAgentLauncher agents = MockAgentLauncher();
  final MockReviewDiffs diffs = MockReviewDiffs();
  final MockCommitter committer = MockCommitter();
  late final Skeptic skeptic;

  void stubLaunches(
    Future<AgentOutcome> Function(String key, Role role, String brief) onLaunch,
  ) {
    when(
      () => agents.runFixed(
        key: any(named: 'key'),
        role: any(named: 'role'),
        brief: any(named: 'brief'),
        inlined: any(named: 'inlined'),
      ),
    ).thenAnswer(
      (Invocation i) => onLaunch(
        i.namedArguments[#key]! as String,
        i.namedArguments[#role]! as Role,
        i.namedArguments[#brief]! as String,
      ),
    );
  }
}
