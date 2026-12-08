import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart' show Supervisor;
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'run_context.freezed.dart';

typedef Log = void Function(String line);

/// ponytail: Keeps the nullable adapters here because `GetIt` cannot register a
/// null, so a null hook falls back to its default.
@Freezed(fromJson: false, toJson: false)
abstract class RunContext with _$RunContext {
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
    BoardRepositoryInterface? board,
    Supervisor? supervisor,
    Ledger? ledger,
    Future<void> Function()? resolveDependencies,
    Future<List<String>> Function()? checkSdk,
  }) = _RunContext;
  const RunContext._();

  String get tag => chainNumber.toString().padLeft(2, '0');
  String get featBranch => featureBranch(topic);
  String get branch => chainBranch(topic, tag);
}
