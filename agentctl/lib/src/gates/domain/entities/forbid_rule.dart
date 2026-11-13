import 'package:agentctl/src/core/failure.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:yaml/yaml.dart';

part 'forbid_rule.freezed.dart';

/// A global `forbid_global:` rule of `tool/agentctl/config.yaml`: a regex that
/// no `lib/` line of any step may add, and why.
@Freezed(fromJson: false, toJson: false)
abstract class ForbidRule with _$ForbidRule {
  const ForbidRule._();

  const factory ForbidRule(String pattern, String why) = _ForbidRule;

  RegExp get regExp => RegExp(pattern);
}

/// Empty when [node] is null.
Either<Failure, List<ForbidRule>> parseForbidGlobal(Object? node) {
  const path = 'tool/agentctl/config.yaml';
  if (node == null) return const Right([]);
  if (node is! YamlList) {
    return Left(Failure.parse(path, 'forbid_global is not a list'));
  }
  final rules = <ForbidRule>[];
  for (final (index, entry) in node.indexed) {
    String? field(String key) {
      final v = entry is YamlMap ? entry[key] : null;
      return v is String && v.trim().isNotEmpty ? v : null;
    }

    final pattern = field('pattern');
    if (pattern == null) {
      return Left(
        Failure.parse(path, 'forbid_global[$index] needs a non-empty pattern'),
      );
    }
    final why = field('why');
    if (why == null) {
      return Left(
        Failure.parse(path, 'forbid_global[$index] needs a non-empty why'),
      );
    }
    final rule = ForbidRule(pattern, why);
    try {
      rule.regExp;
    } on FormatException catch (e) {
      return Left(
        Failure.parse(
          path,
          'forbid_global[$index] pattern does not compile: ${e.message}',
        ),
      );
    }
    rules.add(rule);
  }
  return rules.isEmpty ? const Right([]) : Right(List.unmodifiable(rules));
}
