import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

class _CoverRule extends LintRule {
  _CoverRule(this.id, this.covers);

  @override
  final String id;

  @override
  final List<String> covers;

  @override
  String get guide => 'docs/guides/code_style.md#Naming';

  @override
  bool appliesTo(String path) => true;

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => const <LintViolation>[];
}

Map<String, String> _workspaceLessons() {
  final String? hostRoot = Platform.environment['WS_ROOT'];
  final Directory dir = Directory('${hostRoot ?? '.missing'}/docs/lessons');
  if (!dir.existsSync()) {
    return const <String, String>{};
  }
  return <String, String>{
    for (final FileSystemEntity f in dir.listSync())
      if (f is File && f.path.endsWith('.md'))
        f.path.split('/').last: f.readAsStringSync(),
  };
}

void main() {
  final LintRule rule = _CoverRule('smriti/clock', <String>['DateTime.now']);

  group('lessonsDuplicatingRules', () {
    test('reports an entry containing a covers keyword', () {
      final List<String> hits = lessonsDuplicatingRules(
        <LintRule>[rule],
        <String, String>{'a.md': '- never call DateTime.now in blocs'},
      );

      expect(hits, <String>[
        'a.md: smriti/clock covers "DateTime.now": - never call DateTime.now in blocs',
      ]);
    });

    test('matches case-insensitively', () {
      final List<String> hits = lessonsDuplicatingRules(
        <LintRule>[rule],
        <String, String>{'a.md': '- use datetime.NOW sparingly'},
      );

      expect(hits, hasLength(1));
    });

    test('ignores header and prose lines', () {
      final List<String> hits = lessonsDuplicatingRules(
        <LintRule>[rule],
        <String, String>{
          'a.md': '# DateTime.now\nDateTime.now is bad\n## DateTime.now',
        },
      );

      expect(hits, isEmpty);
    });

    test('returns nothing when no entry matches', () {
      final List<String> hits = lessonsDuplicatingRules(
        <LintRule>[rule],
        <String, String>{'a.md': '- prefer small widgets'},
      );

      expect(hits, isEmpty);
    });

    test('truncates the entry to 100 characters', () {
      final String entry = '- DateTime.now ${'x' * 200}';

      final List<String> hits = lessonsDuplicatingRules(
        <LintRule>[rule],
        <String, String>{'a.md': entry},
      );

      expect(hits.single, endsWith(': ${entry.substring(0, 100)}'));
    });

    test('ignores a rule with no covers', () {
      final List<String> hits = lessonsDuplicatingRules(
        <LintRule>[_CoverRule('smriti/x', const <String>[])],
        <String, String>{'a.md': '- anything at all'},
      );

      expect(hits, isEmpty);
    });
  });

  group('rulesWithoutCovers', () {
    test('lists ids whose covers is empty', () {
      final List<String> ids = rulesWithoutCovers(<LintRule>[
        rule,
        _CoverRule('smriti/empty', const <String>[]),
      ]);

      expect(ids, <String>['smriti/empty']);
    });
  });

  group('workspace', () {
    test('every default and change rule lists covers', () {
      expect(
        rulesWithoutCovers(<LessonCovering>[
          ...defaultLintRules(),
          ...defaultChangeRules(),
        ]),
        isEmpty,
      );
    });

    test('no lesson entry duplicates a rule', () {
      expect(
        lessonsDuplicatingRules(<LessonCovering>[
          ...defaultLintRules(),
          ...defaultChangeRules(),
        ], _workspaceLessons()),
        isEmpty,
      );
    });
  });
}
