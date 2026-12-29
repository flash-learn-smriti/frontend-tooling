import 'package:agentctl/src/core/failure.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:yaml/yaml.dart';

part 'package_baseline.freezed.dart';

// quality-ignore: computational-isolation — loadYaml only parses the manifest text passed in, so this method touches no file.

@freezed
abstract class PackageBaseline with _$PackageBaseline {
  const factory PackageBaseline({
    required String version,
    required Set<String> deps,
    required Set<String> devDeps,
    required bool flutter,
    @Default(<String, String>{}) Map<String, String> constraints,
  }) = _PackageBaseline;

  static Either<Failure, PackageBaseline> fromPubspec(String text) {
    final Object? yaml;
    try {
      yaml = loadYaml(text);
    } on YamlException catch (e) {
      return Left<Failure, PackageBaseline>(
        Failure.parse('pubspec.yaml', e.message),
      );
    }
    if (yaml is! YamlMap) {
      return const Left<Failure, PackageBaseline>(
        Failure.parse('pubspec.yaml', 'not a map'),
      );
    }
    final List<YamlMap> sections = <YamlMap>[
      for (final String name in const <String>[
        'dependencies',
        'dev_dependencies',
      ])
        if (yaml[name] is YamlMap) yaml[name] as YamlMap else YamlMap(),
    ];
    return Right<Failure, PackageBaseline>(
      PackageBaseline(
        version: '${yaml['version'] ?? ''}',
        deps: sections[0].keys.cast<Object>().map((Object k) => '$k').toSet(),
        devDeps: sections[1].keys
            .cast<Object>()
            .map((Object k) => '$k')
            .toSet(),
        flutter: sections.any(
          (YamlMap s) => s.values.cast<Object?>().any(
            (Object? v) => v is YamlMap && v['sdk'] == 'flutter',
          ),
        ),
        constraints: <String, String>{
          for (final YamlMap s in sections)
            for (final MapEntry<dynamic, dynamic> e in s.entries)
              if (e.value is String) '${e.key}': e.value as String,
        },
      ),
    );
  }
}
