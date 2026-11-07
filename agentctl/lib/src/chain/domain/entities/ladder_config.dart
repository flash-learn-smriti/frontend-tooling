import 'package:agentctl/src/agents/domain/roles.dart' as defs;
import 'package:agentctl/src/core/failure.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'ladder_config.freezed.dart';

const _configPath = 'tool/agentctl/config.yaml';
const _models = ['haiku', 'sonnet', 'opus'];
const _efforts = ['low', 'medium', 'high'];

/// Where a ladder role starts and stops; null keeps the ladder's own end.
@Freezed(fromJson: false, toJson: false)
abstract class RoleRungs with _$RoleRungs {
  const factory RoleRungs({int? start, int? max}) = _RoleRungs;
}

/// The escalation ladder (`ladder:` and `roles:` in
/// `tool/agentctl/config.yaml`): its rungs, and per ladder role the rung it
/// starts at and the last one it may use. No key: today's five rungs, every
/// role from rung 1 to the last.
@Freezed(fromJson: false, toJson: false)
abstract class LadderConfig with _$LadderConfig {
  const LadderConfig._();

  const factory LadderConfig({
    @Default(defs.ladder) List<defs.Rung> rungs,
    @Default(<String, RoleRungs>{}) Map<String, RoleRungs> roles,
  }) = _LadderConfig;

  int startRung(String role) => roles[role]?.start ?? 1;

  int maxRung(String role) => roles[role]?.max ?? rungs.length;
}

/// The `ladder:` node of config.yaml (null: today's five rungs) → rungs, or a
/// parse failure.
Either<Failure, List<defs.Rung>> parseLadder(Object? node) {
  if (node == null) return const Right(defs.ladder);
  if (node is! List || node.isEmpty) {
    return const Left(
      Failure.parse(_configPath, 'ladder must be a non-empty list'),
    );
  }
  final rungs = <defs.Rung>[];
  for (final (i, entry) in node.indexed) {
    if (entry is! Map) {
      return Left(
        Failure.parse(_configPath, 'ladder[$i] needs a model and an effort'),
      );
    }
    final model = entry['model'];
    if (model is! String || !_models.contains(model)) {
      return Left(
        Failure.parse(
          _configPath,
          'ladder[$i].model must be one of ${_models.join(', ')}',
        ),
      );
    }
    final effort = entry['effort'];
    if (effort is! String || !_efforts.contains(effort)) {
      return Left(
        Failure.parse(
          _configPath,
          'ladder[$i].effort must be one of ${_efforts.join(', ')}',
        ),
      );
    }
    rungs.add(defs.Rung(i + 1, model, effort));
  }
  return Right(rungs);
}

/// The `roles:` node of config.yaml (null: none) → per-role rung bounds, or a
/// parse failure.
Either<Failure, Map<String, RoleRungs>> parseRoles(
  Object? node,
  int rungCount,
) {
  if (node == null) return const Right({});
  if (node is! Map) {
    return const Left(Failure.parse(_configPath, 'roles is not a map'));
  }
  final out = <String, RoleRungs>{};
  for (final MapEntry(:key, :value) in node.entries) {
    final name = '$key';
    if (defs.roles[name]?.onLadder != true) {
      return Left(
        Failure.parse(
          _configPath,
          'roles.$name is not a ladder role '
          '(${[for (final r in defs.roles.values)
            if (r.onLadder) r.name].join(', ')})',
        ),
      );
    }
    if (value is! Map) {
      return Left(
        Failure.parse(
          _configPath,
          'roles.$name needs start_rung and/or max_rung',
        ),
      );
    }
    Failure? bad;
    int? rung(String field) {
      final v = value[field];
      if (v == null) return null;
      if (v is! int || v < 1 || v > rungCount) {
        bad ??= Failure.parse(
          _configPath,
          'roles.$name.$field must be a rung from 1 to $rungCount',
        );
        return null;
      }
      return v;
    }

    final start = rung('start_rung');
    if (bad != null) return Left(bad!);
    final max = rung('max_rung');
    if (bad != null) return Left(bad!);
    if ((start ?? 1) > (max ?? rungCount)) {
      return Left(
        Failure.parse(
          _configPath,
          'roles.$name start_rung ${start ?? 1} is beyond its max_rung '
          '${max ?? rungCount}',
        ),
      );
    }
    out[name] = RoleRungs(start: start, max: max);
  }
  return Right(out);
}
