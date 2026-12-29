import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/spec_docs.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart' show right;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../support/mocks.dart';
import '../../support/recording_shell.dart';

const String _kProgressReq =
    '---\nstatus: Draft\n---\n'
    '| **Status** | Draft |\n'
    '| **Last updated** | 2026-01-01 |\n'
    '| **PR** | _none yet_ |\n\n'
    '<!-- progress:start -->\n<!-- progress:end -->\n';

const String _kHaltedReq =
    '---\nstatus: Draft\n---\n'
    '| **Status** | Draft |\n'
    '| **Last updated** | 2026-01-01 |\n'
    '| **PR** | _none yet_ |\n\n'
    '<!-- progress:start -->\n'
    '| Chain | What | Status | Commits | Updated |\n'
    '| --- | --- | --- | --- | --- |\n'
    '| 01 | Data layer | Halted | 0/2 steps | 2026-02-02 |\n'
    '<!-- progress:end -->\n';

String _stepDoc(String id) => '---\nid: $id\n---\n# $id\n';

Workspace _progressWs({
  String requirements = _kProgressReq,
  bool twoChains = false,
  RecordingShell? shell,
}) {
  final Workspace ws =
      Workspace('/w', shell ?? RecordingShell(), files: MemoryFileStore())
        ..write('docs/specs/topic/requirements.md', requirements)
        ..write('docs/specs/topic/plan.md', '')
        ..write(
          'docs/specs/topic/chains/01-data-layer/01-01-a.md',
          _stepDoc('01-01'),
        )
        ..write(
          'docs/specs/topic/chains/01-data-layer/01-02-a.md',
          _stepDoc('01-02'),
        );
  if (twoChains) {
    ws.write('docs/specs/topic/chains/02-api/02-01-a.md', _stepDoc('02-01'));
  }
  return ws;
}

MockGitRepositoryInterface _git({
  Set<String> doneSteps = const <String>{},
  Set<String> wrappedChains = const <String>{},
}) {
  final MockGitRepositoryInterface git = MockGitRepositoryInterface();
  final Set<String> escapedDone = <String>{
    for (final String id in doneSteps) RegExp.escape(id),
  };
  when(() => git.findTrailerCommit(any())).thenAnswer((Invocation inv) async {
    final Map<String, String> trailers =
        inv.positionalArguments.single as Map<String, String>;
    if (trailers['Phase'] == 'wrapup') {
      return right(
        wrappedChains.contains(trailers['Chain']) ? 'abcdef1234' : null,
      );
    }
    return right(escapedDone.contains(trailers['Step']) ? 'deadbeef' : null);
  });
  return git;
}

const String _kDoc = '''
| **Status** | Draft |
| **Last updated** | 2026-01-01 |
| **PR** | _none yet_ |

<!-- progress:start -->
| Chain | What | Status | Commits | Updated |
| --- | --- | --- | --- | --- |
| 01 | Data layer | Halted | 1/3 steps | 2026-02-02 |
<!-- progress:end -->
''';

void main() {
  test('titleOf humanises a topic', () {
    expect(titleOf('browse_page'), 'Browse page');
    expect(titleOf('data-layer'), 'Data layer');
  });

  test('issueUrl handles ssh and https remotes', () {
    expect(
      issueUrl('git@github.com:Shakleen/smriti-frontend.git', '12'),
      'https://github.com/Shakleen/smriti-frontend/issues/12',
    );
    expect(
      issueUrl('https://github.com/o/r', '3'),
      'https://github.com/o/r/issues/3',
    );
    expect(issueUrl('/local/path', '3'), isNull);
  });

  test('renderTemplate fills known keys and leaves unknown ones', () {
    expect(
      renderTemplate('{{a}} {{b}}', <String, String>{'a': 'x'}),
      'x {{b}}',
    );
  });

  test('previousRows reads status and date per chain', () {
    expect(previousRows(_kDoc), <String, (String, String)>{
      '01': ('Halted', '2026-02-02'),
    });
  });

  test('applyProgress rewrites the block and metadata cells', () {
    final String table = renderProgress(<ChainProgress>[
      ChainProgress('01', 'Data layer', 'Done', '3/3 steps', '2026-03-03'),
    ]);
    final String out = applyProgress(
      _kDoc,
      table,
      'Done',
      '2026-03-03',
      pr: 'https://pr',
    );
    expect(out, contains('| **Status** | Done |'));
    expect(out, contains('| **Last updated** | 2026-03-03 |'));
    expect(out, contains('| **PR** | https://pr |'));
    expect(
      out,
      contains('| 01 | Data layer | Done | 3/3 steps | 2026-03-03 |'),
    );
    expect(out, isNot(contains('Halted')));
  });

  test('applyProgress mirrors the Status cell into frontmatter status', () {
    const String doc =
        '---\ntags:\n  - spec\nstatus: Draft\n---\n${_kDoc}status: body\n';
    final String out = applyProgress(
      doc,
      renderProgress(const <ChainProgress>[]),
      'Done',
      'd',
    );
    expect(out, startsWith('---\ntags:\n  - spec\nstatus: Done\n---\n'));
    expect(out, endsWith('status: body\n'));
  });

  test('setFrontmatterStatus leaves a doc without frontmatter alone', () {
    expect(setFrontmatterStatus(_kDoc, 'Done'), _kDoc);
    expect(
      setFrontmatterStatus('---\ntopic: x\n---\nstatus: y\n', 'Done'),
      '---\ntopic: x\n---\nstatus: y\n',
    );
  });

  test(
    'setFrontmatterValue replaces an existing key and appends a missing one',
    () {
      const String doc =
          '---\ntopic: x\nestimate_days: 2\n---\n# T\nestimate_days: 9\n';

      final String replaced = setFrontmatterValue(doc, 'estimate_days', '5');
      expect(
        replaced,
        '---\ntopic: x\nestimate_days: 5\n---\n# T\nestimate_days: 9\n',
      );

      final String appended = setFrontmatterValue(doc, 'estimate_steps', '12');
      expect(
        appended,
        '---\ntopic: x\nestimate_days: 2\nestimate_steps: 12\n---\n# T\nestimate_days: 9\n',
      );
      expect(setFrontmatterValue('# T\n', 'a', '1'), '# T\n');
    },
  );

  test(
    'isoDate pads',
    () => expect(isoDate(DateTime(2026, 3, 4)), '2026-03-04'),
  );

  group('progress', () {
    final DateTime now = DateTime(2026, 9, 27);
    const String req = 'docs/specs/topic/requirements.md';

    test('rejects an unknown status', () async {
      await expectLater(
        progress(_progressWs(), _git(), 'topic', now, status: 'stuck'),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            '--status must be one of pending|in_progress|halted|done',
          ),
        ),
      );
    });

    test('a spec with no progress is Planned, with pending chains and no '
        'date yet', () async {
      final Workspace ws = _progressWs();
      final GateResult r = await progress(ws, _git(), 'topic', now);
      expect(r.data['status'], 'Planned');
      expect(r.data['chains'], <String, String>{'01': 'Pending'});
      expect(
        ws.read(req),
        allOf(
          startsWith('---\nstatus: Planned\n---\n'),
          contains('| **Status** | Planned |'),
          contains('| **Last updated** | 2026-09-27 |'),
          contains('| 01 | Data layer | Pending | 0/2 steps | — |'),
        ),
      );
    });

    test('a done step makes its chain In progress, dated today', () async {
      final Workspace ws = _progressWs();
      final GateResult r = await progress(
        ws,
        _git(doneSteps: const <String>{'01-01'}),
        'topic',
        now,
      );
      expect(r.data['status'], 'In progress');
      expect(
        ws.read(req),
        contains('| 01 | Data layer | In progress | 1/2 steps | 2026-09-27 |'),
      );
    });

    test(
      'a wrap-up commit makes the chain Done and names its commit',
      () async {
        final Workspace ws = _progressWs();
        final GateResult r = await progress(
          ws,
          _git(
            doneSteps: const <String>{'01-01', '01-02'},
            wrappedChains: const <String>{'01'},
          ),
          'topic',
          now,
        );
        expect(r.data['status'], 'Done');
        expect(
          ws.read(req),
          contains(
            '| 01 | Data layer | Done | 2/2 steps · wrap-up `abcdef12` | '
            '2026-09-27 |',
          ),
        );
      },
    );

    test('a chain status override applies only to its own chain', () async {
      final Workspace ws = _progressWs(twoChains: true);
      final GateResult r = await progress(
        ws,
        _git(),
        'topic',
        now,
        chain: 2,
        status: 'halted',
      );
      expect(r.data['chains'], <String, String>{
        '01': 'Pending',
        '02': 'Halted',
      });
      expect(r.data['status'], 'In progress');
      expect(
        ws.read(req),
        contains('| 02 | Api | Halted | 0/1 steps | 2026-09-27 |'),
      );
    });

    test(
      'an earlier label that is not Pending is kept, with its date',
      () async {
        final Workspace ws = _progressWs(requirements: _kHaltedReq);
        final GateResult r = await progress(ws, _git(), 'topic', now);
        expect(r.data['chains'], <String, String>{'01': 'Halted'});
        expect(r.data['status'], 'In progress');
        expect(
          ws.read(req),
          contains('| 01 | Data layer | Halted | 0/2 steps | 2026-02-02 |'),
        );
      },
    );

    test('an open pull request URL fills the PR cell', () async {
      final RecordingShell shell = RecordingShell()
        ..on(
          (String exe, List<String> args) => exe == 'gh',
          const ProcResult(0, 'https://github.com/o/r/pull/7\n', ''),
        );
      final Workspace ws = _progressWs(shell: shell);
      await progress(ws, _git(), 'topic', now);
      expect(
        ws.read(req),
        contains('| **PR** | https://github.com/o/r/pull/7 |'),
      );
    });

    test('a failing gh keeps the PR cell as it was', () async {
      final RecordingShell shell = RecordingShell()
        ..on(
          (String exe, List<String> args) => exe == 'gh',
          const ProcResult(1, '', ''),
        );
      final Workspace ws = _progressWs(shell: shell);
      await progress(ws, _git(), 'topic', now);
      expect(ws.read(req), contains('| **PR** | _none yet_ |'));
    });
  });
}
