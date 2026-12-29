import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

const String kPrompt = 'tool/agentctl/prompts/implement.md';

ChangedLine _line(int line, String text) =>
    ChangedLine(line: line, text: text, hunk: 0);

String _message(String path) =>
    "a literal stub marker in `$path` trips the green gate's stub scan; "
    "list the prompt in the step's files:";

List<LintViolation> _run(List<FileChange> files, {StepAllowances? step}) =>
    PromptStubRule(promptDir: 'tool/agentctl/prompts/')
        .check(ChangeSet(base: 'origin/dev', files: files, step: step));

List<String> _check(List<FileChange> files, {StepAllowances? step}) => <String>[
  for (final LintViolation v in _run(files, step: step))
    '${v.path}:${v.line} ${v.message}',
];

void main() {
  setUpAll(kFixtureHost.applyLayout);
  group('PromptStubRule identity', () {
    test('has the rule id and guide', () {
      final PromptStubRule rule = PromptStubRule(
        promptDir: 'tool/agentctl/prompts/',
      );
      expect(rule.id, 'smriti/prompt-stub');
      expect(rule.guide, 'docs/guides/planning.md#Step files');
    });

    test('covers the stub marker phrase', () {
      expect(
        PromptStubRule(promptDir: 'tool/agentctl/prompts/').covers,
        equals(<String>['smriti/prompt-stub', 'stub markers out of']),
      );
    });

    test('appears in the default change rules', () {
      expect(
        defaultChangeRules().map((ChangeRule r) => r.id),
        contains('smriti/prompt-stub'),
      );
    });
  });

  group('PromptStubRule flags', () {
    test('an added line with tdd-stub in an unlisted prompt', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: kPrompt,
            added: <ChangedLine>[_line(14, 'Leave a // tdd-stub marker.')],
          ),
        ], step: const StepAllowances()),
        <String>['$kPrompt:14 ${_message(kPrompt)}'],
      );
    });

    test('every added line carrying the marker', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: kPrompt,
            added: <ChangedLine>[
              _line(3, 'tdd-stub one'),
              _line(4, 'clean'),
              _line(8, 'two tdd-stub'),
            ],
          ),
        ], step: const StepAllowances()),
        <String>[
          '$kPrompt:3 ${_message(kPrompt)}',
          '$kPrompt:8 ${_message(kPrompt)}',
        ],
      );
    });

    test('a prompt in a nested directory', () {
      const String path = 'tool/agentctl/prompts/sub/review.md';
      expect(
        _check(<FileChange>[
          FileChange(path: path, added: <ChangedLine>[_line(1, 'tdd-stub')]),
        ], step: const StepAllowances(files: <String>[kPrompt])),
        <String>['$path:1 ${_message(path)}'],
      );
    });

    test('each unlisted prompt in change order', () {
      expect(
        _check(<FileChange>[
          FileChange(path: kPrompt, added: <ChangedLine>[_line(2, 'tdd-stub')]),
          FileChange(
            path: 'tool/agentctl/prompts/b.md',
            added: <ChangedLine>[_line(1, 'tdd-stub')],
          ),
        ], step: const StepAllowances()),
        <String>[
          '$kPrompt:2 ${_message(kPrompt)}',
          'tool/agentctl/prompts/b.md:1 ${_message('tool/agentctl/prompts/b.md')}',
        ],
      );
    });

    test('a step listing another prompt does not exempt this one', () {
      expect(
        _check(<FileChange>[
          FileChange(path: kPrompt, added: <ChangedLine>[_line(1, 'tdd-stub')]),
        ], step: const StepAllowances(files: <String>['tool/agentctl/x.md'])),
        <String>['$kPrompt:1 ${_message(kPrompt)}'],
      );
    });
  });

  group('PromptStubRule passes', () {
    test('without a promptDir', () {
      expect(
        PromptStubRule()
            .check(
              ChangeSet(
                base: 'origin/dev',
                files: <FileChange>[
                  FileChange(
                    path: kPrompt,
                    added: <ChangedLine>[_line(1, 'tdd-stub')],
                  ),
                ],
                step: const StepAllowances(),
              ),
            )
            .map((LintViolation v) => v.path),
        isEmpty,
      );
    });

    test('without a step', () {
      expect(
        _check(<FileChange>[
          FileChange(path: kPrompt, added: <ChangedLine>[_line(1, 'tdd-stub')]),
        ]),
        isEmpty,
      );
    });

    test('a prompt the step lists in files', () {
      expect(
        _check(<FileChange>[
          FileChange(path: kPrompt, added: <ChangedLine>[_line(1, 'tdd-stub')]),
        ], step: const StepAllowances(files: <String>[kPrompt])),
        isEmpty,
      );
    });

    test('a removed line carrying the marker', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: kPrompt,
            removed: <ChangedLine>[_line(1, 'tdd-stub')],
            added: <ChangedLine>[_line(1, 'clean')],
          ),
        ], step: const StepAllowances()),
        isEmpty,
      );
    });

    test('added lines without the marker', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: kPrompt,
            added: <ChangedLine>[_line(1, 'a stub is fine here')],
          ),
        ], step: const StepAllowances()),
        isEmpty,
      );
    });

    test('the marker in a file outside the prompts directory', () {
      expect(
        _check(<FileChange>[
          FileChange(
            path: 'tool/agentctl/lib/x.dart',
            added: <ChangedLine>[_line(1, 'tdd-stub')],
          ),
        ], step: const StepAllowances()),
        isEmpty,
      );
    });
  });

  group('PromptStubRule violation shape', () {
    test('carries the rule id, guide, path and line', () {
      final List<LintViolation> v = _run(<FileChange>[
        FileChange(path: kPrompt, added: <ChangedLine>[_line(6, 'tdd-stub')]),
      ], step: const StepAllowances());
      expect(v, hasLength(1));
      expect(v.single.rule, 'smriti/prompt-stub');
      expect(v.single.guide, 'docs/guides/planning.md#Step files');
      expect(v.single.path, kPrompt);
      expect(v.single.line, 6);
    });
  });
}
