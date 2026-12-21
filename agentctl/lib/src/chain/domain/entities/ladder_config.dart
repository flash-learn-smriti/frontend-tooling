import 'package:agentctl/src/agents/domain/roles.dart' as defs;
import 'package:agentctl/src/core/failure.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'ladder_config.freezed.dart';

const String _configPath = 'tool/agentctl/config.yaml';
const List<String> _models = <String>['haiku', 'sonnet', 'opus'];
const List<String> _efforts = <String>['low', 'medium', 'high'];

@Freezed(fromJson: false, toJson: false)
abstract class RoleRungs with _$RoleRungs {
  const factory RoleRungs({int? start, int? max}) = _RoleRungs;
}

@Freezed(fromJson: false, toJson: false)
abstract class LadderConfig with _$LadderConfig {
  const factory LadderConfig({
    @Default(defs.ladder) List<defs.Rung> rungs,
    @Default(<String, RoleRungs>{}) Map<String, RoleRungs> roles,
  }) = _LadderConfig;
  const LadderConfig._();

  int startRung(String role) => roles[role]?.start ?? 1;

  int maxRung(String role) => roles[role]?.max ?? rungs.length;
}

Either<Failure, List<defs.Rung>> parseLadder(Object? node) {
  if (node == null) {
    return const Right<Failure, List<defs.Rung>>(defs.ladder);
  }
  if (node is! List || node.isEmpty) {
    return const Left<Failure, List<defs.Rung>>(
      Failure.parse(_configPath, 'ladder must be a non-empty list'),
    );
  }
  final List<defs.Rung> rungs = <defs.Rung>[];
  for (final (int i, Object? entry) in node.indexed) {
    if (entry is! Map) {
      return Left<Failure, List<defs.Rung>>(
        Failure.parse(_configPath, 'ladder[$i] needs a model and an effort'),
      );
    }
    final Object? model = entry['model'];
    if (model is! String || !_models.contains(model)) {
      return Left<Failure, List<defs.Rung>>(
        Failure.parse(
          _configPath,
          'ladder[$i].model must be one of ${_models.join(', ')}',
        ),
      );
    }
    final Object? effort = entry['effort'];
    if (effort is! String || !_efforts.contains(effort)) {
      return Left<Failure, List<defs.Rung>>(
        Failure.parse(
          _configPath,
          'ladder[$i].effort must be one of ${_efforts.join(', ')}',
        ),
      );
    }
    rungs.add(defs.Rung(i + 1, model, effort));
  }
  return Right<Failure, List<defs.Rung>>(rungs);
}

Either<Failure, Map<String, RoleRungs>> parseRoles(
  Object? node,
  int rungCount,
) {
  if (node == null) {
    return const Right<Failure, Map<String, RoleRungs>>(<String, RoleRungs>{});
  }
  if (node is! Map) {
    return const Left<Failure, Map<String, RoleRungs>>(
      Failure.parse(_configPath, 'roles is not a map'),
    );
  }
  final Map<String, RoleRungs> out = <String, RoleRungs>{};
  for (final MapEntry<Object?, Object?>(key: Object? key, value: Object? value)
      in node.entries) {
    final String name = '$key';
    if (defs.roles[name]?.onLadder != true) {
      return Left<Failure, Map<String, RoleRungs>>(
        Failure.parse(
          _configPath,
          'roles.$name is not a ladder role '
          '(${<String>[for (final defs.Role r in defs.roles.values)
            if (r.onLadder) r.name].join(', ')})',
        ),
      );
    }
    if (value is! Map) {
      return Left<Failure, Map<String, RoleRungs>>(
        Failure.parse(
          _configPath,
          'roles.$name needs start_rung and/or max_rung',
        ),
      );
    }
    Failure? bad;
    int? rung(String field) {
      final Object? v = value[field];
      if (v == null) {
        return null;
      }
      if (v is! int || v < 1 || v > rungCount) {
        bad ??= Failure.parse(
          _configPath,
          'roles.$name.$field must be a rung from 1 to $rungCount',
        );
        return null;
      }
      return v;
    }

    final int? start = rung('start_rung');
    if (bad != null) {
      return Left<Failure, Map<String, RoleRungs>>(bad!);
    }
    final int? max = rung('max_rung');
    if (bad != null) {
      return Left<Failure, Map<String, RoleRungs>>(bad!);
    }
    if ((start ?? 1) > (max ?? rungCount)) {
      return Left<Failure, Map<String, RoleRungs>>(
        Failure.parse(
          _configPath,
          'roles.$name start_rung ${start ?? 1} is beyond its max_rung '
          '${max ?? rungCount}',
        ),
      );
    }
    out[name] = RoleRungs(start: start, max: max);
  }
  return Right<Failure, Map<String, RoleRungs>>(out);
}
