import 'dart:convert';

import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/plan/presentation/plan_check.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:test/test.dart';

import '_fixture.dart';

void main() {
  late Fixture f;

  setUp(() async {
    f = (await Fixture.create())
      ..write('docs/specs/topic/plan.md', kPlan2)
      ..delete('docs/specs/topic/chains/01-first/01-02-b.md');
  });
  tearDown(() => f.dispose());

  List<String> issuesFor(
    String step, {
    Budgets budgets = const Budgets(),
    Set<String> done = const <String>{},
  }) {
    f.write('docs/specs/topic/chains/01-first/01-01-a.md', step);
    return planIssuesOf(f, budgets: budgets, done: done);
  }

  test('a step inside every limit passes', () {
    expect(Plan.load(f.ws, 'topic').format, 2);
    expect(issuesFor(stepFile2()), isEmpty);
  });

  test('a plan without format 2 is retired', () async {
    const String decisions =
        '| # | Topic | Decision |\n| --- | --- | --- |\n| D1 | x | y |\n';
    for (final String plan in <String>[
      decisions,
      '---\nformat: 1\n---\n$decisions',
    ]) {
      f.write('docs/specs/topic/plan.md', plan);
      final GateResult r = await planCheck(
        f.ws,
        GitRepository(f.ws, InfraRetry(clock: const SystemClock())),
        'topic',
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.ok, isFalse);
      expect(
        r.data['issues'],
        contains(
          'docs/specs/topic/plan.md: format 1 plans are retired; '
          'set format: 2',
        ),
      );
    }
  });

  test('one package per step', () {
    f.write('packages/other/pubspec.yaml', 'name: other\nversion: 0.1.0\n');
    expect(
      issuesFor(
        stepFile2(fields: <String, String>{'packages': '[demo, other]'}),
      ).join('\n'),
      contains('exactly one package'),
    );
  });

  group('passes_at_red', () {
    String step(String passes) => stepFile2(
      fields: <String, String>{
        'tests':
            '\n  - file: packages/demo/test/answer_01_01_test.dart'
            '\n    cases: ["answers 42", "keeps the order"]',
        'passes_at_red': passes,
      },
    );

    test('names cases of the step, leaving one to fail', () {
      expect(issuesFor(step('["keeps the order"]')), isEmpty);
    });

    test('a name that is no case of the step is an issue', () {
      expect(
        issuesFor(step('["keeps the ordr"]')).join('\n'),
        contains('passes_at_red: "keeps the ordr" is not a case of this step'),
      );
    });

    test('naming every case leaves nothing to fail', () {
      expect(
        issuesFor(step('["answers 42", "keeps the order"]')).join('\n'),
        contains('passes_at_red names every case'),
      );
    });

    test('must be a list', () {
      expect(
        issuesFor(step('"keeps the order"')).join('\n'),
        contains('passes_at_red must be a list of case names'),
      );
    });
  });

  test('one test file of at most six cases', () {
    final String cases = List<String>.generate(
      7,
      (int i) => '"case $i"',
    ).join(', ');
    final String issues = issuesFor(
      stepFile2(
        fields: <String, String>{
          'tests':
              '\n  - file: packages/demo/test/a_test.dart\n    cases: [$cases]'
              '\n  - file: packages/demo/test/b_test.dart\n    cases: ["x"]',
          'verify':
              '["cd packages/demo && flutter test --no-pub test/a_test.dart"]',
        },
      ),
    ).join('\n');
    expect(issues, contains('2 test files'));
    expect(issues, contains('8 cases'));
  });

  test('files: lists one to three hand-written lib files of the package', () {
    expect(
      issuesFor(stepFile2(fields: <String, String>{'files': ''})).join('\n'),
      contains('files: is empty'),
    );
    final List<String> four = List<String>.generate(
      4,
      (int i) => 'packages/demo/lib/f$i.dart',
    );
    expect(
      issuesFor(
        stepFile2(fields: <String, String>{'files': '[${four.join(', ')}]'}),
      ).join('\n'),
      contains('4 files'),
    );
    final String wrong = issuesFor(
      stepFile2(
        fields: <String, String>{
          'files':
              '[packages/demo/test/x_test.dart, packages/demo/lib/a.g.dart]',
        },
      ),
    ).join('\n');
    expect(wrong, contains("x_test.dart is not under the package's lib/"));
    expect(wrong, contains('a.g.dart is generated'));
  });

  test('verify names test files and never runs codegen', () {
    final String issues = issuesFor(
      stepFile2(
        fields: <String, String>{
          'verify':
              '["cd packages/demo && flutter test --no-pub", '
              '"cd packages/demo && flutter test --no-pub test/", '
              '"just codegen", "cd packages/demo && dart run build_runner build"]',
        },
      ),
    ).join('\n');
    expect(
      RegExp('runs a whole package or folder').allMatches(issues),
      hasLength(2),
    );
    expect(RegExp('runs codegen').allMatches(issues), hasLength(2));
  });

  group('tool/agentctl steps', () {
    const String selfHosting =
        '---\nstatus: Draft\nself_hosting: true\n---\n# Topic\n';

    String step({String runner = '', String verify = ''}) => stepFile2(
      fields: <String, String>{
        'packages': '[tool/agentctl]',
        'runner': runner,
        'files': '[tool/agentctl/lib/x.dart]',
        'tests':
            '\n  - file: tool/agentctl/test/x_test.dart'
            '\n    cases: ["answers 42"]',
        'verify': verify.isEmpty
            ? '["cd tool/agentctl && dart analyze --fatal-infos && '
                  'dart test test/x_test.dart"]'
            : '[${jsonEncode(verify)}]',
      },
    );

    String stepWith(Map<String, String> fields) => stepFile2(
      fields: <String, String>{
        'packages': '[tool/agentctl]',
        'tests':
            '\n  - file: tool/agentctl/test/x_test.dart'
            '\n    cases: ["answers 42"]',
        'verify': '["cd tool/agentctl && dart test test/x_test.dart"]',
        ...fields,
      },
    );

    setUp(() => f.write('tool/agentctl/pubspec.yaml', 'name: agentctl\n'));

    test('an agent step on tool/agentctl passes when the spec is self-hosting '
        '(A1)', () {
      f.write('docs/specs/topic/requirements.md', selfHosting);
      expect(issuesFor(step()), isEmpty);
    });

    test('an agent step on tool/agentctl fails without the flag naming '
        'self_hosting (A2)', () {
      expect(
        issuesFor(step()).join('\n'),
        contains('tool/agentctl needs self_hosting: true in requirements.md'),
      );
    });

    test('a human step on tool/agentctl passes without the flag (A2)', () {
      expect(issuesFor(step(runner: 'human')), isEmpty);
    });

    test('verify cd tool/agentctl && dart test with no test file is rejected '
        '(A22)', () {
      f.write('docs/specs/topic/requirements.md', selfHosting);
      for (final String command in <String>[
        'cd tool/agentctl && dart test',
        'cd tool/agentctl && dart test test/',
        'cd tool/agentctl && dart test -r expanded',
      ]) {
        expect(
          issuesFor(step(verify: command)).join('\n'),
          contains('runs a whole package or folder'),
          reason: command,
        );
      }
    });

    test('verify just agentctl-test is rejected for an agent step (A22)', () {
      f.write('docs/specs/topic/requirements.md', selfHosting);
      expect(
        issuesFor(step(verify: 'just agentctl-test')).join('\n'),
        contains('runs a whole package or folder'),
      );
    });

    test(
      'verify cd tool/agentctl && dart test test/x_test.dart passes (A22)',
      () {
        f.write('docs/specs/topic/requirements.md', selfHosting);
        expect(
          issuesFor(
            step(
              verify:
                  'cd tool/agentctl && dart test -r expanded test/x_test.dart',
            ),
          ),
          isEmpty,
        );
      },
    );

    test('a tool/agentctl step may list tool/agentctl/config.yaml and prompts '
        'in files (A14)', () {
      f.write('docs/specs/topic/requirements.md', selfHosting);
      expect(
        issuesFor(
          stepWith(<String, String>{
            'files':
                '[tool/agentctl/config.yaml, tool/agentctl/prompts/x.md, '
                'tool/agentctl/hooks/pre_edit.sh]',
          }),
        ),
        isEmpty,
      );
    });

    test('a tool/agentctl step may not list a test file or a generated file '
        'in files', () {
      f.write('docs/specs/topic/requirements.md', selfHosting);
      final String issues = issuesFor(
        stepWith(<String, String>{
          'files':
              '[tool/agentctl/test/x_test.dart, tool/agentctl/lib/a.g.dart, '
              'tool/agentctl/pubspec.yaml]',
        }),
      ).join('\n');
      expect(
        issues,
        contains(
          'files: tool/agentctl/test/x_test.dart is not a hand-written '
          'non-test file under tool/agentctl',
        ),
      );
      expect(issues, contains('a.g.dart is generated'));
      expect(
        issues,
        contains('files: tool/agentctl/pubspec.yaml is not a hand-written'),
      );
    });
  });

  group('tdd: refactor', () {
    String refactor([Map<String, String> fields = const <String, String>{}]) =>
        stepFile2(
          fields: <String, String>{
            'tdd': 'refactor',
            'tests': '',
            'stubs': '',
            ...fields,
          },
        );

    test('a refactor step with no tests and one lib file passes in a Flutter '
        'package (A23)', () {
      f.write(
        'packages/demo/pubspec.yaml',
        'name: demo\nversion: 0.1.0\ndependencies:\n  flutter:\n'
            '    sdk: flutter\n',
      );
      expect(issuesFor(refactor()), isEmpty);
    });

    test('a refactor step with tests is rejected (A23)', () {
      expect(
        issuesFor(
          stepFile2(fields: <String, String>{'tdd': 'refactor', 'stubs': ''}),
        ).join('\n'),
        contains('tdd: refactor cannot declare tests'),
      );
    });

    test('a refactor step with stubs, goldens or passes_at_red is rejected '
        'naming each (A23)', () {
      final String issues = issuesFor(
        refactor(<String, String>{
          'stubs': '|\n  int answer();',
          'goldens': '[packages/demo/test/goldens/a_golden_test.dart]',
          'passes_at_red': '["x"]',
        }),
      ).join('\n');
      for (final String key in <String>['stubs', 'goldens', 'passes_at_red']) {
        expect(issues, contains('tdd: refactor cannot declare $key'));
      }
    });

    test('a refactor step may declare goldens: none with a reason', () {
      expect(
        issuesFor(
          refactor(<String, String>{
            'goldens': '"none — values move verbatim, no pixel changes"',
          }),
        ),
        isEmpty,
      );
    });

    test('goldens: none without a reason is still not a list of files', () {
      expect(
        issuesFor(refactor(<String, String>{'goldens': 'none'})).join('\n'),
        contains('goldens must be a list of files'),
      );
    });

    test('a refactor step with four files is rejected (A23)', () {
      final List<String> four = List<String>.generate(
        4,
        (int i) => 'packages/demo/lib/f$i.dart',
      );
      expect(
        issuesFor(refactor(<String, String>{'files': '[${four.join(', ')}]'}))
            .join('\n'),
        contains('4 files'),
      );
    });
  });

  test("Do has at most six bullets, one nesting level; Don't is required", () {
    final String bullets = List<String>.generate(
      7,
      (int i) => '- Thing $i.',
    ).join('\n');
    expect(
      issuesFor(
        stepFile2(
          body: "## Goal\n\nx\n\n## Do\n\n$bullets\n\n## Don't\n\n- y\n",
        ),
      ).join('\n'),
      contains('7 Do bullets'),
    );
    expect(
      issuesFor(
        stepFile2(
          body: "## Goal\n\nx\n\n## Do\n\n- a\n  - b\n    - c\n\n## Don't\n\n- y\n",
        ),
      ).join('\n'),
      contains('nested more than one level'),
    );
    expect(
      issuesFor(stepFile2(body: '## Goal\n\nx\n\n## Do\n\n- a\n')).join('\n'),
      contains("no \"## Don't\" section"),
    );
  });

  test('read: whole files only when small; sections must exist', () {
    f.write('docs/guides/big.md', '# Big\n\n${'x' * 9000}\n\n## Part\n\nok\n');
    expect(
      issuesFor(
        stepFile2(fields: <String, String>{'read': '[docs/guides/big.md]'}),
      ).join('\n'),
      contains('read: docs/guides/big.md is 9'),
    );
    expect(
      issuesFor(
        stepFile2(
          fields: <String, String>{'read': '["docs/guides/big.md#Part"]'},
        ),
      ),
      isEmpty,
    );
    expect(
      issuesFor(
        stepFile2(
          fields: <String, String>{'read': '["docs/guides/big.md#Nope"]'},
        ),
      ).join('\n'),
      contains('has no heading "Nope"'),
    );
  });

  test('the brief must fit the brief token budget', () {
    final String issues = issuesFor(
      stepFile2(),
      budgets: const Budgets(briefTokens: 50),
    ).join('\n');
    expect(issues, contains('brief is about'));
    expect(issues, contains('over the 50-token budget'));
  });

  test('a step already run is not re-measured against grown files', () {
    const String exemplar = 'packages/demo/test/shape_test.dart';
    f.write(exemplar, List<String>.filled(201, '// x').join('\n'));
    final String step = stepFile2(
      fields: <String, String>{'exemplar': exemplar},
    );
    const Budgets tight = Budgets(briefTokens: 50);
    expect(issuesFor(step, budgets: tight), isNotEmpty);
    expect(issuesFor(step, budgets: tight, done: <String>{'01-01'}), isEmpty);
    expect(
      issuesFor(
        stepFile2(fields: <String, String>{'title': ''}),
        done: <String>{'01-01'},
      ).join('\n'),
      contains('title is empty'),
    );
  });

  group('exemplar', () {
    const String path = 'packages/demo/test/shape_test.dart';
    String issues(String exemplar) =>
        issuesFor(stepFile2(fields: <String, String>{'exemplar': exemplar}))
            .join('\n');

    test('an existing short test file passes; none at all passes', () {
      f.write(path, 'void main() {}\n');
      expect(issues(path), isEmpty);
      expect(issuesFor(stepFile2()), isEmpty);
    });

    test('a missing file is an issue', () {
      expect(issues(path), contains('exemplar: $path does not exist'));
    });

    test('a file that is not a *_test.dart is an issue', () {
      f.write('packages/demo/test/helper.dart', 'void main() {}\n');
      expect(
        issues('packages/demo/test/helper.dart'),
        contains('is not *_test.dart'),
      );
    });

    test('a file over 200 lines is an issue', () {
      f.write(path, List<String>.filled(201, '// x').join('\n'));
      expect(issues(path), contains('201 lines: at most 200'));
      f.write(path, List<String>.filled(200, '// x').join('\n'));
      expect(issues(path), isEmpty);
    });

    test('the exemplar counts toward the test-writer brief budget', () {
      f.write(path, List<String>.filled(200, '// ${'x' * 80}').join('\n'));
      final String step = stepFile2(fields: <String, String>{'exemplar': path});
      expect(issuesFor(step), isEmpty);
      final String issues = issuesFor(
        step,
        budgets: const Budgets(briefTokens: 3000),
      ).join('\n');
      expect(issues, contains('test-writer brief is about'));
      expect(issues, isNot(contains(': brief is about')));
    });

    test('must be one path, not a list', () {
      expect(issues('[a, b]'), contains('exemplar must be one path'));
    });
  });

  test('plan-check reports a forbid_global that does not compile', () {
    f.write(
      'tool/agentctl/config.yaml',
      'forbid_global:\n  - {pattern: "(unclosed", why: x}\n',
    );
    expect(issuesFor(stepFile2()).join('\n'), contains('forbid_global'));
    f.write(
      'tool/agentctl/config.yaml',
      'forbid_global:\n  - {pattern: "print\\\\(", why: x}\n',
    );
    expect(issuesFor(stepFile2()), isEmpty);
  });

  test('a step that names a goal is told to drop it', () {
    expect(
      issuesFor(stepFile2(fields: <String, String>{'goal': 'G1'})).join('\n'),
      contains('format 2 has no goals'),
    );
  });

  group('briefs', () {
    test('inline read: sections and, for the implementer, the tests', () {
      f
        ..write(
          'docs/guides/g.md',
          '# G\n\nintro\n\n## Part\n\nthe part\n\n## Next\n\nno\n',
        )
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{'read': '["docs/guides/g.md#Part"]'},
          ),
        )
        ..write(
          'packages/demo/test/answer_01_01_test.dart',
          'void main() {}\n',
        );
      final Plan plan = Plan.load(f.ws, 'topic');
      final Step step = plan.step('01-01');
      final String implementer = stepContext(
        f.ws,
        plan,
        step,
        role('implementer'),
        budgets: budgetsOf(f),
      ).text;
      expect(implementer, contains('the part'));
      expect(implementer, isNot(contains('no\n')));
      expect(implementer, contains('void main() {}'));
      expect(implementer, contains('`packages/demo/lib/demo.dart`'));
      final String writer = stepContext(
        f.ws,
        plan,
        step,
        role('test-writer'),
        budgets: budgetsOf(f),
      ).text;
      expect(writer, contains('the part'));
      expect(writer, isNot(contains('void main() {}')));
    });

    test('a section runs to the next heading of its level or above', () {
      const String doc = '# T\n\n## A\n\na\n\n### A1\n\na1\n\n## B\n\nb\n';
      expect(markdownSection(doc, 'A'), '## A\n\na\n\n### A1\n\na1');
      expect(markdownSection(doc, 'Z'), isNull);
    });
  });
}
