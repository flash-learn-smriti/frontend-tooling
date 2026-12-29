import 'dart:convert';

import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/domain/entities/forbid_rule.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:fpdart/fpdart.dart';
import 'package:yaml/yaml.dart';

class ConfigRepository implements ConfigRepositoryInterface {
  const ConfigRepository(this.configPath, {this.files = const IoFileStore()});

  final String configPath;
  final FileStore files;

  Either<Failure, Object?> _root() {
    final Map<String, Object?> overrides = HostProfile.current.configOverrides;
    if (!files.exists(configPath)) {
      return Right<Failure, Object?>(
        overrides.isEmpty ? null : loadYaml(jsonEncode(overrides)),
      );
    }
    return files.read(configPath).flatMap((String text) {
      try {
        final Object? root = loadYaml(text);
        return Right<Failure, Object?>(
          root is Map && overrides.isNotEmpty
              ? loadYaml(jsonEncode(mergeConfig(root, overrides)))
              : root,
        );
      } on YamlException catch (e) {
        return Left<Failure, Object?>(Failure.parse(_displayPath, e.message));
      }
    });
  }

  @override
  Either<Failure, AgentctlConfig?> board() => _root().flatMap(
    (Object? root) => root == null || (root is Map && root['board'] == null)
        ? const Right<Failure, AgentctlConfig?>(null)
        : parseAgentctlConfig(root)
              .map<AgentctlConfig?>((AgentctlConfig c) => c),
  );

  @override
  Either<Failure, Budgets> budgets() => _root().flatMap(
    (Object? root) => parseBudgets(_section(root, 'budgets')),
  );

  @override
  Either<Failure, LadderConfig> ladder() => _root().flatMap((Object? root) {
    return parseLadder(_section(root, 'ladder')).flatMap(
      (List<Rung> rungs) =>
          parseRoles(_section(root, 'roles'), rungs.length).map(
            (Map<String, RoleRungs> roles) =>
                LadderConfig(rungs: rungs, roles: roles),
          ),
    );
  });

  @override
  Either<Failure, List<ForbidRule>> forbidGlobal() => _root().flatMap(
    (Object? root) => parseForbidGlobal(_section(root, 'forbid_global')),
  );

  Object? _section(Object? root, String key) => root is Map ? root[key] : null;
}

const String _displayPath = 'tool/agentctl/config.yaml';

Map<Object?, Object?> mergeConfig(
  Map<Object?, Object?> base,
  Map<Object?, Object?> overrides,
) => <Object?, Object?>{
  ...base,
  for (final MapEntry<Object?, Object?> e in overrides.entries)
    e.key: switch ((base[e.key], e.value)) {
      (final Map<Object?, Object?> a, final Map<Object?, Object?> b) =>
        mergeConfig(a, b),
      _ => e.value,
    },
};
