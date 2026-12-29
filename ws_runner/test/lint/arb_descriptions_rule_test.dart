import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kEn = 'packages/a/lib/l10n/a_en.arb';
const String _kBn = 'packages/a/lib/l10n/a_bn.arb';

List<String> _run(Map<String, String> sources) => <String>[
  for (final LintViolation v in LintEngine(<LintRule>[
    const ArbDescriptionsRule(),
  ]).run(sources))
    '${v.path}:${v.line} ${v.message}',
];

void main() {
  _noWorkspaceTests();
  group('ArbDescriptionsRule', () {
    test('has its id and guide', () {
      const ArbDescriptionsRule rule = ArbDescriptionsRule();
      expect(rule.id, 'smriti/arb-descriptions');
      expect(rule.guide, 'docs/guides/localization.md#Lint rules');
      expect(rule.crossFile, isFalse);
    });

    test('flags a key with no @key entry at the key line', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "@@locale": "en",\n  "hello": "Hello"\n}\n',
        }),
        <String>['$_kEn:3 "hello" has no @hello description'],
      );
    });

    test('flags an @key entry without a description', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "hello": "Hello",\n  "@hello": {\n    "x": "y"\n  }\n}\n',
        }),
        <String>['$_kEn:2 "hello" has no @hello description'],
      );
    });

    test('flags a blank description', () {
      expect(
        _run(<String, String>{
          _kEn:
              '{\n  "hello": "Hello",\n  "@hello": {"description": "   "}\n}\n',
        }),
        <String>['$_kEn:2 "hello" has no @hello description'],
      );
    });

    test('flags an empty description', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "hello": "Hello",\n  "@hello": {"description": ""}\n}\n',
        }),
        hasLength(1),
      );
    });

    test('flags a non-string description', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "hello": "Hello",\n  "@hello": {"description": 5}\n}\n',
        }),
        hasLength(1),
      );
    });

    test('flags an @key whose value is not an object', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "hello": "Hello",\n  "@hello": "oops"\n}\n',
        }),
        <String>['$_kEn:2 "hello" has no @hello description'],
      );
    });

    test('passes a key with a described @key entry', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "@@locale": "en",\n  "hello": "Hello",\n  "@hello": {"description": "Greeting"}\n}\n',
        }),
        isEmpty,
      );
    });

    test('does not treat @@locale or @key entries as message keys', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "@@locale": "en",\n  "hello": "Hello",\n  "@hello": {"description": "d"}\n}\n',
        }),
        isEmpty,
      );
    });

    test('reports each undescribed key at its own line, in order', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "a": "A",\n  "@a": {"description": "ok"},\n  "b": "B",\n  "c": "C"\n}\n',
        }),
        <String>[
          '$_kEn:4 "b" has no @b description',
          '$_kEn:5 "c" has no @c description',
        ],
      );
    });

    test('does not check _bn.arb files', () {
      expect(
        _run(<String, String>{_kBn: '{\n  "hello": "হ্যালো"\n}\n'}),
        isEmpty,
      );
    });

    test('ignores files that are not _en.arb', () {
      expect(
        _run(<String, String>{
          'packages/a/lib/l10n/a_fr.arb': '{\n  "hello": "Salut"\n}\n',
          'packages/a/lib/l10n/other.arb': '{\n  "hello": "x"\n}\n',
        }),
        isEmpty,
      );
    });

    test('skips invalid JSON silently', () {
      expect(_run(<String, String>{_kEn: '{ "hello": '}), isEmpty);
    });

    test('skips a JSON root that is not an object silently', () {
      expect(_run(<String, String>{_kEn: '["hello"]'}), isEmpty);
    });

    test('checks every package own en arb', () {
      expect(
        _run(<String, String>{
          'packages/a/lib/l10n/a_en.arb': '{\n  "x": "X"\n}\n',
          'packages/b/lib/l10n/b_en.arb': '{\n  "y": "Y"\n}\n',
        }),
        <String>[
          'packages/a/lib/l10n/a_en.arb:2 "x" has no @x description',
          'packages/b/lib/l10n/b_en.arb:2 "y" has no @y description',
        ],
      );
    });

    test('passes an empty object', () {
      expect(_run(<String, String>{_kEn: '{}'}), isEmpty);
    });
  });
}

void _noWorkspaceTests() {
  group('ArbDescriptionsRule workspace', () {
    test('a lone en ARB target does not read the workspace', () {
      int reads = 0;
      LintEngine(<LintRule>[const ArbDescriptionsRule()]).run(
        <String, String>{_kEn: '{\n  "hello": "Hello"\n}\n'},
        workspace: () {
          reads++;
          return <String, String>{};
        },
      );
      expect(reads, 0);
    });
  });
}
