import 'package:agentctl/src/plan/domain/amendment_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

void main() {
  final s1 = planStep(1, 1, 'p');
  final s2 = planStep(1, 2, 'p');
  final s3 = planStep(1, 3, 'p');
  final other = planStep(2, 1, 'p');
  final plan = planOf([
    [s1, s2, s3],
    [other],
  ]);
  const refusal = 'not a step file of chain 01 at or after 01-02';

  _amendmentIssuesTests();

  test('edits of the disputed step and a later step of its chain have no '
      'issue (A6)', () {
    expect(amendmentPathIssues(plan, s2, [s2.path, s3.path]), equals([]));
  });

  test('requirements.md, a note and plan.md are not step files of the '
      'chain (A6)', () {
    const paths = [
      'docs/specs/topic/requirements.md',
      'docs/specs/topic/notes/x.md',
      'docs/specs/topic/plan.md',
    ];
    expect(
      amendmentPathIssues(plan, s2, paths),
      equals([for (final p in paths) '$p: $refusal']),
    );
  });

  test('an earlier step of the chain is refused (A6)', () {
    expect(
      amendmentPathIssues(plan, s2, [s1.path, s2.path]),
      equals(['${s1.path}: $refusal']),
    );
  });

  test('a step of another chain is refused (A6)', () {
    expect(
      amendmentPathIssues(plan, s2, [other.path, s3.path]),
      equals(['${other.path}: $refusal']),
    );
  });

  test('a path of no step is refused (A6)', () {
    const path = 'docs/specs/topic/chains/01-a/01-09-a.md';
    expect(amendmentPathIssues(plan, s2, [path]), equals(['$path: $refusal']));
  });

  group('amendedKeyIssues', () {
    final before = _parse(_source);
    List<String> issues(String edited) =>
        amendedKeyIssues(before, _parse(edited));

    test('an edit of the body, tests: cases, files: and passes_at_red: has '
        'no key issue (A7)', () {
      final edited = _edit('case a1', 'case a1 reworded')
          .replaceFirst('- Thing.', '- Other thing entirely.')
          .replaceFirst(
            '  - tool/agentctl/lib/b.dart\n',
            '  - tool/agentctl/lib/b.dart\n  - tool/agentctl/lib/c.dart\n',
          )
          .replaceFirst(
            '  - "case one passes"\n',
            '  - "case one passes"\n  - "case two passes"\n',
          )
          .replaceFirst('add: [yaml]', 'add: [yaml, meta]');
      expect(issues(edited), isEmpty);
    });

    test('a changed stubs: is refused (A7)', () {
      expect(
        issues(_edit('int a()', 'int b()')),
        equals(['${before.path}: amends stubs:']),
      );
    });

    test('a changed packages: is refused (A7)', () {
      expect(
        issues(_edit('[tool/agentctl]', '[tool/agentctl, packages/design]')),
        equals(['${before.path}: amends packages:']),
      );
    });

    test('a changed key outside the amendable ones, such as verify:, is '
        'refused (A7)', () {
      expect(
        issues(_edit('"dart test"', '"dart analyze"')),
        equals(['${before.path}: amends verify:']),
      );
      expect(
        issues(_edit('title: "A step"', 'title: "Another step"')),
        equals(['${before.path}: amends title:']),
      );
    });

    test('an added or a removed key is refused (A7)', () {
      expect(
        issues(_edit('verify:\n  - "dart test"\n', '')),
        equals(['${before.path}: amends verify:']),
      );
      expect(
        issues(_edit('verify:', 'bench: []\nverify:')),
        equals(['${before.path}: amends bench:']),
      );
      expect(
        issues(_edit('verify:\n  - "dart test"\n', 'bench: []\n')),
        equals([
          '${before.path}: amends verify:',
          '${before.path}: amends bench:',
        ]),
      );
    });
  });

  group('tests: and deps:', () {
    final before = _parse(_source);
    const path = 'docs/specs/topic/chains/01-a/01-02-a.md';
    const testsIssue = '$path: amends the test files of tests:';
    const depsIssue = '$path: amends deps: beyond new add: entries';
    List<String> tests(String edited) =>
        amendedTestsIssues(before, _parse(edited));
    List<String> deps(String edited, {required bool disputed}) =>
        amendedDepsIssues(before, _parse(edited), disputed: disputed);

    test('renaming, adding or dropping a case has no issue (A8)', () {
      expect(tests(_edit('case a1', 'case a1 reworded')), equals([]));
      expect(
        tests(_edit('      - "case a2"\n', '      - "case a2"\n      - "n"\n')),
        equals([]),
      );
      expect(tests(_edit('      - "case b1"\n', '')), equals([]));
    });

    test('an added, removed, renamed or reordered test file is refused '
        '(A8)', () {
      const bBlock =
          '  - file: tool/agentctl/test/b_test.dart\n'
          '    cases:\n      - "case b1"\n      - "case b2"\n';
      expect(
        tests(
          _edit('deps:', '${bBlock.replaceFirst('b_test', 'c_test')}deps:'),
        ),
        equals([testsIssue]),
      );
      expect(tests(_edit(bBlock, '')), equals([testsIssue]));
      expect(
        tests(_edit('test/b_test.dart', 'test/c_test.dart')),
        equals([testsIssue]),
      );
      const aBlock =
          '  - file: tool/agentctl/test/a_test.dart\n'
          '    cases:\n      - "case a1"\n      - "case a2"\n';
      expect(
        tests(_edit('$aBlock$bBlock', '$bBlock$aBlock')),
        equals([testsIssue]),
      );
    });

    test('a new add: entry in the disputed step has no issue and is the '
        'added dep (A8)', () {
      final edited = _edit('[yaml]', '[yaml, "collection:^1.19.0"]');
      expect(deps(edited, disputed: true), equals([]));
      expect(
        addedDeps(before, _parse(edited)),
        equals({
          'tool/agentctl': ['collection:^1.19.0'],
        }),
      );
    });

    test('a dropped add: entry or a changed remove: in the disputed step '
        'is refused (A8)', () {
      expect(
        deps(_edit('add: [yaml]', 'add: []'), disputed: true),
        equals([depsIssue]),
      );
      expect(
        deps(_edit('remove: [path]', 'remove: [path, yaml]'), disputed: true),
        equals([depsIssue]),
      );
      expect(
        deps(_edit('remove: [path]', 'remove: []'), disputed: true),
        equals([depsIssue]),
      );
    });

    test('a new package with only add: is accepted, one with remove: is '
        'refused (A8)', () {
      String twoPackages(String second) =>
          _edit(
            '[tool/agentctl]\n',
            '[tool/agentctl, packages/design]\n',
          ).replaceFirst(
            'deps:\n  add: [yaml]\n  remove: [path]\n',
            'deps:\n  tool/agentctl:\n    add: [yaml]\n    remove: [path]\n'
                '  packages/design:\n$second',
          );
      final added = twoPackages('    add: [meta]\n');
      expect(deps(added, disputed: true), equals([]));
      expect(
        addedDeps(before, _parse(added)),
        containsPair('packages/design', ['meta']),
      );
      expect(
        deps(twoPackages('    remove: [meta]\n'), disputed: true),
        equals([depsIssue]),
      );
    });

    test('any deps: change in a later step has no issue (A8)', () {
      expect(
        deps(_edit('add: [yaml]', 'add: []'), disputed: false),
        equals([]),
      );
      expect(
        deps(_edit('remove: [path]', 'remove: [other]'), disputed: false),
        equals([]),
      );
    });

    test('unchanged deps add nothing (A8)', () {
      expect(deps(_source, disputed: true), equals([]));
      expect(addedDeps(before, _parse(_source)), isEmpty);
    });
  });

  group('upgrade:', () {
    const path = 'docs/specs/topic/chains/01-a/01-02-a.md';
    const depsIssue = '$path: amends deps: beyond new add: entries';
    const withUpgrade = 'remove: [path]\n  upgrade: ["path:^1.9.0"]';
    final base = _source.replaceFirst('remove: [path]', withUpgrade);
    final before = _parse(base);
    String edit(String to) => base.replaceFirst(withUpgrade, to);
    List<String> deps(String edited, {required bool disputed}) =>
        amendedDepsIssues(before, _parse(edited), disputed: disputed);

    test('in the disputed step a changed, grown or dropped upgrade: is an '
        'issue (A8)', () {
      expect(base, contains(withUpgrade));
      for (final to in [
        'remove: [path]\n  upgrade: ["path:^1.9.1"]',
        'remove: [path]\n  upgrade: ["path:^1.9.0", "meta:^1.16.0"]',
        'remove: [path]',
      ]) {
        expect(deps(edit(to), disputed: true), equals([depsIssue]));
      }
    });

    test('in the disputed step a package new to deps: with upgrade: entries '
        'is an issue (A8)', () {
      String twoPackages(String second) => _source
          .replaceFirst(
            '[tool/agentctl]\n',
            '[tool/agentctl, packages/design]\n',
          )
          .replaceFirst(
            'deps:\n  add: [yaml]\n  remove: [path]\n',
            'deps:\n  tool/agentctl:\n    add: [yaml]\n    remove: [path]\n'
                '$second',
          );
      final multi = _parse(twoPackages(''));
      final withNew = twoPackages(
        '  packages/design:\n    upgrade: ["path:^1.9.0"]\n',
      );
      expect(
        amendedDepsIssues(multi, _parse(withNew), disputed: true),
        equals([depsIssue]),
      );
    });

    test('in the disputed step new add: entries with upgrade: unchanged '
        'have no issue (A8)', () {
      final edited = edit('remove: [path]\n  upgrade: ["path:^1.9.0"]')
          .replaceFirst('[yaml]', '[yaml, "collection:^1.19.0"]');
      expect(edited, contains('collection:^1.19.0'));
      expect(deps(edited, disputed: true), equals([]));
    });

    test("a later step's upgrade: may change (A8)", () {
      expect(
        deps(
          edit('remove: [path]\n  upgrade: ["path:^1.9.1"]'),
          disputed: false,
        ),
        equals([]),
      );
      expect(deps(edit('remove: [path]'), disputed: false), equals([]));
    });
  });

  group('grownListIssues', () {
    final before = _parse(_source);
    const path = 'docs/specs/topic/chains/01-a/01-02-a.md';
    const filesIssue = '$path: amends files: beyond new entries';
    const casesIssue = '$path: amends passes_at_red: beyond new entries';
    List<String> issues(String edited) =>
        grownListIssues(before, _parse(edited));

    test('a new files: entry and a new passes_at_red: case have no issue '
        '(A8)', () {
      final edited =
          _edit(
            '  - tool/agentctl/lib/b.dart\n',
            '  - tool/agentctl/lib/b.dart\n  - tool/agentctl/lib/c.dart\n',
          ).replaceFirst(
            '  - "case one passes"\n',
            '  - "case one passes"\n  - "case two passes"\n',
          );
      expect(issues(edited), equals([]));
    });

    test('a dropped or replaced files: entry is refused (A8)', () {
      expect(
        issues(_edit('  - tool/agentctl/lib/b.dart\n', '')),
        equals([filesIssue]),
      );
      expect(issues(_edit('lib/b.dart', 'lib/c.dart')), equals([filesIssue]));
    });

    test('a dropped passes_at_red: case is refused (A8)', () {
      expect(
        issues(_edit('  - "case one passes"\n', '')),
        equals([casesIssue]),
      );
    });

    test('reordered entries of either list have no issue (A8)', () {
      final edited =
          _edit(
            '  - tool/agentctl/lib/a.dart\n  - tool/agentctl/lib/b.dart\n',
            '  - tool/agentctl/lib/b.dart\n  - tool/agentctl/lib/a.dart\n',
          ).replaceFirst(
            '  - "case one passes"\n',
            '  - "case one passes"\n  - "case two passes"\n',
          );
      final reordered = edited.replaceFirst(
        '  - "case one passes"\n  - "case two passes"\n',
        '  - "case two passes"\n  - "case one passes"\n',
      );
      expect(issues(reordered), equals([]));
    });

    test('files: grown past three entries is refused with its count '
        '(A8)', () {
      final edited = _edit(
        '  - tool/agentctl/lib/b.dart\n',
        '  - tool/agentctl/lib/b.dart\n'
            '  - tool/agentctl/lib/c.dart\n'
            '  - tool/agentctl/lib/d.dart\n',
      );
      expect(
        issues(edited),
        equals(['$path: files: lists 4 files, at most 3']),
      );
    });
  });

  group('amendedBodyIssues', () {
    final before = _parse(_source);
    final above = '${before.path}: amends the text above ## Goal';
    final headings = '${before.path}: amends the ## headings';
    List<String> issues(String edited) =>
        amendedBodyIssues(before, _parse(edited));

    test("changes inside Goal, Do and Don't have no issue (A9)", () {
      final edited = _edit('Do it.', 'Do it differently.')
          .replaceFirst('- Thing.', '- Thing.\n\n### Sub\n\n- More.')
          .replaceFirst('- Other thing.', '- Another thing.');
      expect(issues(edited), isEmpty);
    });

    test('a changed H1 or Part of line is refused (A9)', () {
      expect(
        issues(_edit('# 01-02 · A step', '# 01-02 · B step')),
        equals([above]),
      );
      expect(
        issues(_edit('Part of [[specs/topic/plan|plan]].', 'Part of [[x]].')),
        equals([above]),
      );
      expect(issues(_edit('plan]].\n', 'plan]]. \n')), equals([above]));
    });

    test('an added or a removed ## heading is refused (A9)', () {
      expect(
        issues(_edit("## Don't", "## Extra\n\nx\n\n## Don't")),
        equals([headings]),
      );
      expect(
        issues(_edit("## Don't\n\n- Other thing.\n", '')),
        equals([headings]),
      );
    });

    test('a renamed or reordered ## heading is refused (A9)', () {
      expect(issues(_edit('## Do\n', '## Steps\n')), equals([headings]));
      expect(
        issues(
          _edit('## Goal\n\nDo it.\n\n## Do\n', '## Do\n\nDo it.\n\n## Goal\n'),
        ),
        equals([headings]),
      );
    });
  });
}

const _source = '''
---
id: 01-02
title: "A step"
packages: [tool/agentctl]
tdd: strict
stubs: |
  // lib/a.dart
  int a() => throw UnimplementedError('tdd-stub');
files:
  - tool/agentctl/lib/a.dart
  - tool/agentctl/lib/b.dart
passes_at_red:
  - "case one passes"
verify:
  - "dart test"
tests:
  - file: tool/agentctl/test/a_test.dart
    cases:
      - "case a1"
      - "case a2"
  - file: tool/agentctl/test/b_test.dart
    cases:
      - "case b1"
      - "case b2"
deps:
  add: [yaml]
  remove: [path]
---
# 01-02 · A step

Part of [[specs/topic/plan|plan]].

## Goal

Do it.

## Do

- Thing.

## Don't

- Other thing.
''';

void _amendmentIssuesTests() {
  group('amendmentIssues', () {
    const path3 = 'docs/specs/topic/chains/01-a/01-03-a.md';
    late String source3;
    late Step disputed;
    late Plan plan3;

    setUp(() {
      source3 = _edit('id: 01-02', 'id: 01-03');
      disputed = _parse(_source);
      plan3 = planOf([
        [disputed, _parse(source3, path: path3)],
      ]);
    });

    String grown(String source, int lines) => source.replaceFirst(
      '- Thing.',
      '- Thing.\n${[for (var i = 0; i < lines; i++) '- extra $i'].join('\n')}',
    );

    List<String> issues(int lines2, int lines3) => amendmentIssues(
      plan3,
      disputed,
      {disputed.path: _source, path3: source3},
      {disputed.path: grown(_source, lines2), path3: grown(source3, lines3)},
    );

    test('an edit of the disputed step and a later step within the limits '
        'has no issue (A10)', () {
      expect(issues(1, 1), isEmpty);
    });

    test('edits changing 40 lines in all have no issue (A10)', () {
      expect(issues(20, 20), isEmpty);
    });

    test('edits changing 41 lines in all are refused (A10)', () {
      expect(
        issues(20, 21),
        equals(['the amendment changes 41 lines, more than 40']),
      );
    });

    test('an edit that does not parse is refused (A7)', () {
      expect(
        amendmentIssues(
          plan3,
          disputed,
          {disputed.path: _source},
          {disputed.path: '# no frontmatter'},
        ),
        equals(['${disputed.path}: does not parse as a step file']),
      );
    });

    test('issues of every rule are collected, the path issues first '
        '(A6, A8)', () {
      const planPath = 'docs/specs/topic/plan.md';
      final edited = _edit(
        'int a()',
        'int b()',
      ).replaceFirst('  - tool/agentctl/lib/b.dart\n', '');
      expect(
        amendmentIssues(
          plan3,
          disputed,
          {planPath: 'old', disputed.path: _source},
          {planPath: 'new', disputed.path: edited},
        ),
        equals([
          '$planPath: not a step file of chain 01 at or after 01-02',
          '${disputed.path}: amends stubs:',
          '${disputed.path}: amends files: beyond new entries',
        ]),
      );
    });

    test('an edit equal to the file changes nothing (A10)', () {
      expect(
        amendmentIssues(
          plan3,
          disputed,
          {disputed.path: _source},
          {disputed.path: _source},
        ),
        isEmpty,
      );
    });
  });
}

Step _parse(
  String source, {
  String path = 'docs/specs/topic/chains/01-a/01-02-a.md',
}) => Step.parse(path, source);

String _edit(String from, String to) {
  expect(_source, contains(from));
  return _source.replaceFirst(from, to);
}
