import 'package:agentctl/src/plan/domain/spec_docs.dart';
import 'package:test/test.dart';

const _doc = '''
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
    expect(renderTemplate('{{a}} {{b}}', {'a': 'x'}), 'x {{b}}');
  });

  test('previousRows reads status and date per chain', () {
    expect(previousRows(_doc), {'01': ('Halted', '2026-02-02')});
  });

  test('applyProgress rewrites the block and metadata cells', () {
    final table = renderProgress([
      ChainProgress('01', 'Data layer', 'Done', '3/3 steps', '2026-03-03'),
    ]);
    final out = applyProgress(
      _doc,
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
    final doc =
        '---\ntags:\n  - spec\nstatus: Draft\n---\n${_doc}status: body\n';
    final out = applyProgress(doc, renderProgress(const []), 'Done', 'd');
    expect(out, startsWith('---\ntags:\n  - spec\nstatus: Done\n---\n'));
    expect(out, endsWith('status: body\n'));
  });

  test('setFrontmatterStatus leaves a doc without frontmatter alone', () {
    expect(setFrontmatterStatus(_doc, 'Done'), _doc);
    expect(
      setFrontmatterStatus('---\ntopic: x\n---\nstatus: y\n', 'Done'),
      '---\ntopic: x\n---\nstatus: y\n',
    );
  });

  test(
    'setFrontmatterValue replaces an existing key and appends a missing one',
    () {
      const doc =
          '---\ntopic: x\nestimate_days: 2\n---\n# T\nestimate_days: 9\n';

      final replaced = setFrontmatterValue(doc, 'estimate_days', '5');
      expect(
        replaced,
        '---\ntopic: x\nestimate_days: 5\n---\n# T\nestimate_days: 9\n',
      );

      final appended = setFrontmatterValue(doc, 'estimate_steps', '12');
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
}
