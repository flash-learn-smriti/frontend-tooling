import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

// lint-allow: smriti/test-mirror — the root analysis_options.yaml, not a lib file
void main() {
  test(
    'the root analysis_options makes an unawaited seeding future an error',
    () {
      final YamlMap options = loadYaml(
        File('../../analysis_options.yaml').readAsStringSync(),
      ) as YamlMap;
      final YamlMap analyzer = options['analyzer'] as YamlMap;
      final YamlMap errors = analyzer['errors'] as YamlMap;
      final YamlMap linter = options['linter'] as YamlMap;
      final YamlMap rules = linter['rules'] as YamlMap;
      expect(errors['unawaited_futures'], 'error');
      expect(rules['unawaited_futures'], isTrue);
    },
  );
}
