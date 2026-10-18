import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/orchestrator/board.dart';
import 'package:agentctl/src/orchestrator/gate_override.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/supervisor.dart' show Supervisor;
import 'package:agentctl/src/orchestrator/trusted_root.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'run_context.freezed.dart';

typedef Log = void Function(String line);

/// The run's immutable inputs. The nullable adapters live here because GetIt
/// cannot register a null; a null hook means its default.
@Freezed(fromJson: false, toJson: false)
abstract class RunContext with _$RunContext {
  const RunContext._();

  const factory RunContext({
    required String topic,
    required int chainNumber,
    required bool selfHosting,
    required Budgets budgets,
    required LadderConfig ladderConfig,
    required String sdk,
    required bool retry,
    required String historyPath,
    required Log log,
    required DateTime started,
    GateOverride? gateOverride,
    TrustedRoot? root,
    Board? board,
    Supervisor? supervisor,
    Future<void> Function()? resolveDependencies,
    Future<List<String>> Function()? checkSdk,
  }) = _RunContext;

  String get tag => chainNumber.toString().padLeft(2, '0');
  String get featBranch => featureBranch(topic);
  String get branch => chainBranch(topic, tag);
}
