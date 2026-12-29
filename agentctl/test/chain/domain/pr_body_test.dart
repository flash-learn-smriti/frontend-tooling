import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/pr_body.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/templates.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

Chain _chain(List<Step> steps) => Chain(1, '/specs/01-feat-login', steps);

Step _step(String id, String title) => Step(
  path: '/specs/01-feat-login/$id.md',
  fields: <String, Object?>{'id': id, 'title': title},
  body: '',
  issues: const <String>[],
);

Finding _finding(
  String id,
  String title, {
  bool refuted = false,
  bool deferred = false,
  String deferReason = '',
}) => Finding(
  id: id,
  data: <String, Object?>{
    'title': title,
    'file': 'x.dart',
    'line': 7,
    'category': 'tests',
  },
  refuted: refuted,
  deferred: deferred,
  deferReason: deferReason,
);

Ledger _ledger(List<LedgerRow> rows) {
  final Ledger ledger = Ledger(
    '/w/chain-01.jsonl',
    files: MemoryFileStore(),
    clock: const SystemClock(),
  );
  for (final LedgerRow row in rows) {
    ledger.record(row);
  }
  return ledger;
}

String _render({
  String template = '{{checklist}}',
  Chain? chain,
  List<TrailerCommit> commits = const <TrailerCommit>[],
  List<LedgerRow> rows = const <LedgerRow>[],
  Map<String, Object?> disputes = const <String, Object?>{},
  Map<String, ReviewState> reviews = const <String, ReviewState>{},
  int? chainIssue,
  int? featureIssue,
  String stack = '',
  String lessons = '',
  List<String> goldens = const <String>[],
}) => renderChainPr(
  Templates(
    Workspace('/w', const IoShell(), files: MemoryFileStore()),
    read: (String _) => template,
  ),
  ChainPrFacts(
    topic: 'login',
    chain: chain ?? _chain(const <Step>[]),
    status: 'ready',
    commits: commits,
    ledger: _ledger(rows),
    disputes: disputes,
    reviews: reviews,
    chainIssue: chainIssue,
    featureIssue: featureIssue,
    featureBranch: 'feat-login',
    narrative: '',
    started: DateTime.utc(2026, 1, 1, 10),
    now: DateTime.utc(2026, 1, 1, 10),
    stack: stack,
    lessons: lessons,
    goldens: goldens,
  ),
);

void main() {
  test('with no commits or rows, the placeholders read their empty text', () {
    expect(
      _render(
        template:
            '{{closes}}|{{stack}}|{{issue}}|{{status}}|{{feature_branch}}'
            '|{{chain}}|{{topic}}',
      ),
      'tracked in its sub-issue|Targets `feat-login`|the feature issue|ready'
      '|feat-login|01|login\n',
    );
    expect(
      _render(),
      '- [ ] chain gate\n- [ ] spec review\n- [ ] quality review\n',
    );
  });

  test('closes and issue name the chain and feature issues, and a given stack '
      'replaces the target line', () {
    expect(
      _render(
        template: '{{closes}}|{{stack}}|{{issue}}',
        chainIssue: 11,
        featureIssue: 20,
        stack: 'Stacked on #19',
      ),
      'Closes #11|Stacked on #19|#20\n',
    );
  });

  test('the checklist ticks steps, the chain gate and reviews from their '
      'trailers, and lists rungs in phase order', () {
    final Chain chain = _chain(<Step>[
      _step('01-01', 'Add parser'),
      _step('01-02', 'Wire cli'),
    ]);
    expect(
      _render(
        chain: chain,
        commits: const <TrailerCommit>[
          TrailerCommit('a', 'red', <String, String>{
            'Chain': '01',
            'Step': '01-01',
            'Phase': 'red',
            'Rung': '2',
          }),
          TrailerCommit('b', 'polish', <String, String>{
            'Chain': '01',
            'Step': '01-01',
            'Phase': 'polish',
            'Rung': '3',
          }),
          TrailerCommit('c', 'snap', <String, String>{
            'Chain': '01',
            'Step': '01-01',
            'Phase': 'snap',
            'Rung': '1',
          }),
          TrailerCommit('d', 'green', <String, String>{
            'Chain': '01',
            'Step': '01-01',
            'Phase': 'green',
          }),
          TrailerCommit('e', 'done', <String, String>{
            'Chain': '01',
            'Step': '01-01',
            'Phase': 'done',
          }),
          TrailerCommit('f', 'done', <String, String>{
            'Chain': '02',
            'Step': '01-02',
            'Phase': 'done',
          }),
          TrailerCommit('g', 'gate', <String, String>{
            'Chain': '01',
            'Phase': 'chain-gate',
          }),
          TrailerCommit('h', 'review', <String, String>{
            'Chain': '01',
            'Phase': 'review',
            'Review': 'quality',
          }),
        ],
      ),
      '- [x] 01-01 Add parser · red r2 · green (no agent) · snap r1 · polish r3\n'
      '- [ ] 01-02 Wire cli\n'
      '- [x] chain gate\n'
      '- [ ] spec review\n'
      '- [x] quality review\n',
    );
  });

  test('the gates line reads the last chain gate row and its verdict', () {
    expect(
      _render(
        template: '{{gates}}',
        rows: const <LedgerRow>[
          LedgerRow.gate(
            gate: 'chain-gate 01',
            ok: true,
            exit: 0,
            summary: 'all green',
            seconds: 5,
          ),
          LedgerRow.gate(
            gate: 'check 01',
            ok: true,
            exit: 0,
            summary: 'unrelated',
            seconds: 5,
          ),
          LedgerRow.gate(
            gate: 'chain-gate 01',
            ok: false,
            exit: 1,
            summary: 'lint failed',
            seconds: 9,
          ),
        ],
      ),
      '- chain: ❌ lint failed\n',
    );
    expect(
      _render(
        template: '{{gates}}',
        rows: const <LedgerRow>[
          LedgerRow.gate(
            gate: 'chain-gate 01',
            ok: true,
            exit: 0,
            summary: 'all green',
            seconds: 5,
          ),
        ],
      ),
      '- chain: ✅ all green\n',
    );
  });

  test('reviews list each stage with confirmed and refuted counts, and strike '
      'through refuted findings', () {
    expect(
      _render(
        template: '{{review}}',
        reviews: <String, ReviewState>{
          'spec': ReviewState(
            findings: <Finding>[
              _finding('S1', 'Missing guard'),
              _finding('S2', 'Bad idea', refuted: true),
            ],
          ),
          'clone': const ReviewState(findings: <Finding>[]),
        },
      ),
      '**Spec compliance:** 1 confirmed, 1 refuted.\n'
      '- S1 tests: Missing guard\n'
      '- ~~S2 tests: Bad idea~~ (refuted)\n'
      '**Clone check:** 0 confirmed, 0 refuted.\n',
    );
  });

  test('deferred findings that are not refuted go in a table with pipes '
      'escaped and newlines flattened', () {
    expect(
      _render(
        template: '{{deferred}}',
        reviews: <String, ReviewState>{
          'quality': ReviewState(
            findings: <Finding>[
              _finding(
                'Q1',
                'a|b\nc',
                deferred: true,
                deferReason: 'rung 2 | failed',
              ),
              _finding('Q2', 'hidden', deferred: true, refuted: true),
            ],
          ),
        },
      ),
      'The agent could not fix these; they are open comments on this PR.\n'
      '\n'
      '| Finding | Title | File | Reason |\n'
      '| --- | --- | --- | --- |\n'
      r'| Q1 | a\|b c | `x.dart:7` | rung 2 \| failed |'
      '\n',
    );
  });

  test('rulings list each dispute verdict with its reasoning', () {
    expect(
      _render(
        template: '{{rulings}}',
        disputes: <String, Object?>{
          '01-01': <Object?>[
            <String, Object?>{
              'ruling': <String, Object?>{
                'verdict': 'upheld',
                'reasoning': 'the test is fine',
              },
            },
          ],
        },
      ),
      '- 01-01: **upheld** — the test is fine\n',
    );
  });

  test('overrides warn about human verdicts and list each key and reason', () {
    expect(
      _render(
        template: '{{overrides}}',
        rows: const <LedgerRow>[
          LedgerRow.override(key: '01-01/green', reason: 'flaky runner'),
        ],
      ),
      '⚠️ A human replaced these gate verdicts. The work behind them was not '
      'judged by the gate: review it harder.\n'
      '- `01-01/green`: flaky runner\n',
    );
  });

  test('goldens ask for a visual review and list each golden path', () {
    expect(
      _render(
        template: '{{goldens}}',
        goldens: const <String>['packages/a/golden.png', 'b.png'],
      ),
      'Review these in **Files changed** (swipe / onion skin). Merging accepts '
      'them.\n'
      '- packages/a/golden.png\n'
      '- b.png\n',
    );
  });

  test('lessons point at the wrap-up commit when none are given, and given '
      'lessons win over it', () {
    expect(
      _render(
        template: '{{lessons}}',
        commits: const <TrailerCommit>[
          TrailerCommit('w', 'wrap', <String, String>{'Phase': 'wrapup'}),
        ],
      ),
      '_See the wrap-up commit._\n',
    );
    expect(
      _render(
        template: '{{lessons}}',
        lessons: 'Keep it small.',
        commits: const <TrailerCommit>[
          TrailerCommit('w', 'wrap', <String, String>{'Phase': 'wrapup'}),
        ],
      ),
      'Keep it small.\n',
    );
  });
}
