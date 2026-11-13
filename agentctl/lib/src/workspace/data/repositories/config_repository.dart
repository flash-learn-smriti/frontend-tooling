import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/domain/entities/forbid_rule.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:fpdart/fpdart.dart';
import 'package:yaml/yaml.dart';

class ConfigRepository implements ConfigRepositoryInterface {
  const ConfigRepository(this.configPath, {this.files = const IoFileStore()});

  final String configPath;
  final FileStore files;

  Either<Failure, Object?> _root() {
    if (!files.exists(configPath)) return const Right(null);
    return files.read(configPath).flatMap((text) {
      try {
        return Right(loadYaml(text));
      } on YamlException catch (e) {
        return Left(Failure.parse(_displayPath, e.message));
      }
    });
  }

  @override
  Either<Failure, AgentctlConfig?> board() => _root().flatMap(
    (root) => root == null
        ? const Right(null)
        : parseAgentctlConfig(root).map<AgentctlConfig?>((c) => c),
  );

  @override
  Either<Failure, Budgets> budgets() =>
      _root().flatMap((root) => parseBudgets(_section(root, 'budgets')));

  @override
  Either<Failure, LadderConfig> ladder() => _root().flatMap((root) {
    return parseLadder(_section(root, 'ladder')).flatMap(
      (rungs) => parseRoles(
        _section(root, 'roles'),
        rungs.length,
      ).map((roles) => LadderConfig(rungs: rungs, roles: roles)),
    );
  });

  @override
  Either<Failure, List<ForbidRule>> forbidGlobal() => _root().flatMap(
    (root) => parseForbidGlobal(_section(root, 'forbid_global')),
  );

  Object? _section(Object? root, String key) => root is Map ? root[key] : null;
}

const _displayPath = 'tool/agentctl/config.yaml';
