import 'package:agentctl/src/plan/domain/entities/migrated_note.dart';
import 'package:agentctl/src/plan/domain/entities/old_entry.dart';
import 'package:agentctl/src/plan/domain/migrated_docs.dart';
import 'package:agentctl/src/plan/domain/migrated_notes.dart';
import 'package:agentctl/src/plan/domain/old_entries.dart';
import 'package:test/test.dart';

const String _kBody =
    '# T\n'
    '\n'
    '## Decisions\n'
    '\n'
    'Settled during planning, see below.\n'
    '\n'
    '| # | Topic | Decision |\n'
    '| --- | --- | --- |\n'
    '| D1 | Scope | Only the command. *(planner)* |\n'
    '| D2 | Links | Keep [[planning|guide]] and `a\\|b`. (user) |\n'
    '\n'
    'Closing prose.\n'
    '\n'
    '| Package | From | To | Step |\n'
    '| --- | --- | --- | --- |\n'
    '| a | 1 | 2 | 01-01 |\n';

List<MigratedNote> _notes(String doc) => <MigratedNote>[
  for (final OldEntry e in oldDecisions(doc)) migratedNote('t', e),
];

String _link(MigratedNote n) => noteLink('t', n);

String _plan(String frontmatter) => '$frontmatter$_kBody';

void main() {
  test("replaces the rows with link lines and drops the table's header and "
      'separator (A3)', () {
    final String doc = _plan('---\nformat: 2\n---\n');
    final List<MigratedNote> notes = _notes(doc);
    expect(notes, hasLength(2));

    final String out = migratedPlan(doc, 't', notes);

    expect(
      out,
      '---\nformat: 4\n---\n'
      '# T\n'
      '\n'
      '## Decisions\n'
      '\n'
      'Settled during planning, see below.\n'
      '\n'
      '- ${_link(notes[0])}\n'
      '- ${_link(notes[1])}\n'
      '\n'
      'Closing prose.\n'
      '\n'
      '| Package | From | To | Step |\n'
      '| --- | --- | --- | --- |\n'
      '| a | 1 | 2 | 01-01 |\n',
    );
    expect(out, isNot(contains('| # | Topic | Decision |')));
    expect(out, isNot(contains('| D1 |')));
  });

  test('sets format: 4 over an older format (A3)', () {
    final String doc = _plan('---\nformat: 2\ntopic: t\n---\n');

    final String out = migratedPlan(doc, 't', _notes(doc));

    expect(out, startsWith('---\nformat: 4\ntopic: t\n---\n'));
    expect(out, isNot(contains('format: 2')));
  });

  test('adds format: 4 to frontmatter without one, and frontmatter to a '
      'plan without any (A3)', () {
    final String bare = _plan('---\ntopic: t\n---\n');
    final String withFm = migratedPlan(bare, 't', _notes(bare));
    expect(withFm, startsWith('---\ntopic: t\nformat: 4\n---\n# T\n'));
    expect(withFm, contains('- [[specs/t/notes/d1_scope|D1 — Scope]]'));

    final String none = _plan('');
    final String out = migratedPlan(none, 't', _notes(none));
    expect(out, startsWith('---\nformat: 4\n---\n# T\n'));
    expect(out, contains('- [[specs/t/notes/d2_links|D2 — Links]]'));
    expect(out, isNot(contains('| D1 |')));
  });

  test('keeps the prose under ## Decisions and other tables byte for '
      'byte (A3)', () {
    final String doc = _plan('---\nformat: 2\n---\n');

    final String out = migratedPlan(doc, 't', _notes(doc));

    expect(
      out,
      contains('## Decisions\n\nSettled during planning, see below.\n\n- '),
    );
    expect(
      out,
      endsWith(
        '\n\nClosing prose.\n\n'
        '| Package | From | To | Step |\n'
        '| --- | --- | --- | --- |\n'
        '| a | 1 | 2 | 01-01 |\n',
      ),
    );
  });

  test('returns a format-4 plan without rows unchanged (A6)', () {
    const String doc =
        '---\nformat: 4\n---\n# T\n\n## Decisions\n\n'
        '- [[specs/t/notes/d1_scope|D1 — Scope]]\n';

    expect(migratedPlan(doc, 't', const <MigratedNote>[]), doc);
  });
}
