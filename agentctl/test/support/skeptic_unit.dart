import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/presentation/review/skeptic.dart';
import 'package:mocktail/mocktail.dart';

import 'mocks.dart';
import 'run_unit.dart';

final _idPattern = RegExp(r'"id": "([^"]+)"');

/// The finding ids a skeptic brief lists, in order.
List<String?> briefIds(String brief) =>
    _idPattern.allMatches(brief).map((m) => m.group(1)).toList();

Finding skepticFinding(
  String id, {
  String source = '',
  bool challenged = false,
}) => Finding(
  id: id,
  data: {'title': 'title $id', 'category': 'correctness'},
  source: source,
  challenged: challenged,
);

/// A [Skeptic] wired to a [RunUnit] and mocked collaborators, with the chain
/// base and the unit diff stubbed (`diff of <step>`).
class SkepticUnit {
  SkepticUnit({Budgets budgets = const Budgets()})
    : unit = RunUnit(budgets: budgets) {
    when(() => committer.chainBase()).thenAnswer((_) async => 'base');
    when(() => diffs.unitDiff(any(), any(), any()))
        .thenAnswer((i) async => 'diff of ${i.positionalArguments[1]}');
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
  final agents = MockAgentLauncher();
  final diffs = MockReviewDiffs();
  final committer = MockCommitter();
  late final Skeptic skeptic;

  /// Answers every `runFixed` launch with [onLaunch].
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
      (i) => onLaunch(
        i.namedArguments[#key]! as String,
        i.namedArguments[#role]! as Role,
        i.namedArguments[#brief]! as String,
      ),
    );
  }
}
