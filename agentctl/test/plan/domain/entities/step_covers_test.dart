import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const String kPath = 'docs/specs/t/chains/01-a/01-01-a.md';

const String kCoversYaml = '''
covers:
  A3: ["opens the deck and shows its cards"]
  A5: ["deletes a card", "undoes a delete"]
''';

const String kScalarCoversYaml = '''
covers:
  A4: shows the empty state
''';

const String kNoCoversYaml = '''
id: 01-01
''';

const String kNonMapCoversYaml = '''
covers: [A3]
''';

const String kInnerTestsYaml = '''
tests:
  - file: test/deck_test.dart
    cases: ["opens the deck"]
  - file: test/render_test.dart
    inner: rendering is covered by the golden suite
''';

const String kEmptyInnerYaml = '''
tests:
  - file: test/a_test.dart
    inner: ""
  - file: test/b_test.dart
    inner:
  - file: test/c_test.dart
    cases: ["does a thing"]
''';

const String kNoTestsYaml = '''
id: 01-01
''';

Step kStep(String yaml) => Step(
  path: kPath,
  fields: Map<String, Object?>.from(loadYaml(yaml) as YamlMap),
  body: '',
  issues: const <String>[],
);

void main() {
  group('covers', () {
    test('maps each id to its case names', () {
      expect(kStep(kCoversYaml).covers, <String, List<String>>{
        'A3': <String>['opens the deck and shows its cards'],
        'A5': <String>['deletes a card', 'undoes a delete'],
      });
    });

    test('wraps a scalar case name in a list', () {
      expect(kStep(kScalarCoversYaml).covers, <String, List<String>>{
        'A4': <String>['shows the empty state'],
      });
    });

    test('is empty without covers', () {
      expect(kStep(kNoCoversYaml).covers, isEmpty);
    });

    test('is empty when covers is not a map', () {
      expect(kStep(kNonMapCoversYaml).covers, isEmpty);
    });
  });

  group('innerTests', () {
    test('maps an inner entry file to its reason', () {
      expect(kStep(kInnerTestsYaml).innerTests, <String, String>{
        'test/render_test.dart': 'rendering is covered by the golden suite',
      });
    });

    test('skips entries with an empty or null inner', () {
      expect(kStep(kEmptyInnerYaml).innerTests, isEmpty);
    });

    test('is empty without tests', () {
      expect(kStep(kNoTestsYaml).innerTests, isEmpty);
    });
  });
}
