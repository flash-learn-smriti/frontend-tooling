import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/domain/entities/forbid_rule.dart';
import 'package:fpdart/fpdart.dart';

/// Reads `tool/agentctl/config.yaml` once per call and hands each section to
/// its parser.
abstract interface class ConfigRepositoryInterface {
  /// Right(null) when the file is absent.
  Either<Failure, AgentctlConfig?> board();

  Either<Failure, Budgets> budgets();

  Either<Failure, LadderConfig> ladder();

  Either<Failure, List<ForbidRule>> forbidGlobal();
}
