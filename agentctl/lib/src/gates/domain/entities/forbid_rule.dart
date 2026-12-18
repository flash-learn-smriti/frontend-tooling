import 'package:agentctl/src/core/failure.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:yaml/yaml.dart';

part 'forbid_rule.freezed.dart';

@Freezed(fromJson: false, toJson: false)
abstract class ForbidRule with _$ForbidRule {
  const factory ForbidRule(String pattern, String why) = _ForbidRule;
  const ForbidRule._();

  RegExp get regExp => RegExp(pattern);
}

Either<Failure, List<ForbidRule>> parseForbidGlobal(Object? node) {
  const String path = 'tool/agentctl/config.yaml';
  if (node == null) {
    return const Right<Failure, List<ForbidRule>>(<ForbidRule>[]);
  }
  if (node is! YamlList) {
    return const Left<Failure, List<ForbidRule>>(
      Failure.parse(path, 'forbid_global is not a list'),
    );
  }
  final List<ForbidRule> rules = <ForbidRule>[];
  for (final (int index, dynamic entry) in node.indexed) {
    String? field(String key) {
      final dynamic v = entry is YamlMap ? entry[key] : null;
      return v is String && v.trim().isNotEmpty ? v : null;
    }

    final String? pattern = field('pattern');
    if (pattern == null) {
      return Left<Failure, List<ForbidRule>>(
        Failure.parse(path, 'forbid_global[$index] needs a non-empty pattern'),
      );
    }
    final String? why = field('why');
    if (why == null) {
      return Left<Failure, List<ForbidRule>>(
        Failure.parse(path, 'forbid_global[$index] needs a non-empty why'),
      );
    }
    final ForbidRule rule = ForbidRule(pattern, why);
    try {
      rule.regExp;
    } on FormatException catch (e) {
      return Left<Failure, List<ForbidRule>>(
        Failure.parse(
          path,
          'forbid_global[$index] pattern does not compile: ${e.message}',
        ),
      );
    }
    rules.add(rule);
  }
  return rules.isEmpty
      ? const Right<Failure, List<ForbidRule>>(<ForbidRule>[])
      : Right<Failure, List<ForbidRule>>(List<ForbidRule>.unmodifiable(rules));
}
