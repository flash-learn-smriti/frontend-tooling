import 'package:agentctl/src/core/failure.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:yaml/yaml.dart';

part 'package_baseline.freezed.dart';

/// What `plan-check` measures a package's planned versions and dependencies
/// from: its pubspec at the baseline.
@freezed
abstract class PackageBaseline with _$PackageBaseline {
  const factory PackageBaseline({
    required String version,
    required Set<String> deps,
    required Set<String> devDeps,
    required bool flutter,
    @Default({}) Map<String, String> constraints,
  }) = _PackageBaseline;

  /// A pubspec's version, dependency names and whether it depends on Flutter,
  /// plus each dependency whose value is a string, name → constraint as
  /// written.
  static Either<Failure, PackageBaseline> fromPubspec(String text) {
    final Object? yaml;
    try {
      yaml = loadYaml(text);
    } on YamlException catch (e) {
      return Left(Failure.parse('pubspec.yaml', e.message));
    }
    if (yaml is! YamlMap) {
      return const Left(Failure.parse('pubspec.yaml', 'not a map'));
    }
    final sections = [
      for (final name in const ['dependencies', 'dev_dependencies'])
        yaml[name] is YamlMap ? yaml[name] as YamlMap : YamlMap(),
    ];
    return Right(
      PackageBaseline(
        version: '${yaml['version'] ?? ''}',
        deps: sections[0].keys.map((k) => '$k').toSet(),
        devDeps: sections[1].keys.map((k) => '$k').toSet(),
        flutter: sections.any(
          (s) => s.values.any((v) => v is YamlMap && v['sdk'] == 'flutter'),
        ),
        constraints: {
          for (final s in sections)
            for (final e in s.entries)
              if (e.value is String) '${e.key}': e.value as String,
        },
      ),
    );
  }
}
