import 'package:agentctl/src/plan/domain/entities/migrated_note.dart';
import 'package:agentctl/src/plan/domain/migrated_docs.dart';
import 'package:agentctl/src/plan/domain/migrated_notes.dart';
import 'package:agentctl/src/plan/domain/old_entries.dart';
import 'package:test/test.dart';

const _sentence =
    'Settled during planning — see the **Decisions** table in `plan.md` '
    'beside this note.';

const _doc =
    '---\n'
    'tags:\n'
    '  - spec\n'
    'topic: t\n'
    '---\n'
    '# T  \n'
    '\n'
    '<!-- progress:start -->\n'
    '| Chain | What |\n'
    '<!-- progress:end -->\n'
    '\n'
    'Prose before.\t\n'
    '\n'
    '- **A1** — Given a deck, when it opens,\n'
    '  then the cards show. ^a1\n'
    '\n'
    'Prose between.\n'
    '\n'
    '- **A2** — Then it saves.\n'
    '\n'
    '  - **A3** — Indented one.\n'
    '\n'
    '## Decisions\n'
    '\n'
    '$_sentence\n'
    '\n'
    '## Later\n'
    '\n'
    'Tail.\n';

List<MigratedNote> _notes(String doc) => [
  for (final e in oldExamples(doc)) migratedNote('t', e),
];

String _link(MigratedNote n) => noteLink('t', n);

void main() {
  test('replaces each bullet and its continuation lines with its link line, '
      'in place (A1)', () {
    final notes = _notes(_doc);
    expect(notes, hasLength(3));

    final out = migratedRequirements(_doc, 't', notes).split('\n');

    final first = out.indexOf('- ${_link(notes[0])}');
    expect(first, greaterThan(0));
    expect(out[first - 1], '');
    expect(out[first + 1], '');
    expect(out[first + 2], 'Prose between.');
    expect(out, isNot(contains(startsWith('  then the cards show'))));
    expect(out, isNot(contains(contains('**A1**'))));
    expect(out, isNot(contains(contains('when it opens'))));
    expect(out, isNot(contains(contains('^a1'))));
    expect(out, contains('- ${_link(notes[1])}'));
    expect(out.indexOf('- ${_link(notes[1])}'), greaterThan(first));
    expect(out, isNot(contains(contains('**A2**'))));
  });

  test("keeps the bullet's leading indent before the link (A1)", () {
    final notes = _notes(_doc);
    final out = migratedRequirements(_doc, 't', notes).split('\n');

    expect(out, contains('  - ${_link(notes[2])}'));
    expect(out, contains('- ${_link(notes[0])}'));
    expect(out, isNot(contains(contains('**A3**'))));
  });

  test('keeps every other line byte for byte (A1)', () {
    final notes = _notes(_doc);
    final out = migratedRequirements(_doc, 't', notes);

    expect(
      out,
      '---\n'
      'tags:\n'
      '  - spec\n'
      'topic: t\n'
      '---\n'
      '# T  \n'
      '\n'
      '<!-- progress:start -->\n'
      '| Chain | What |\n'
      '<!-- progress:end -->\n'
      '\n'
      'Prose before.\t\n'
      '\n'
      '- ${_link(notes[0])}\n'
      '\n'
      'Prose between.\n'
      '\n'
      '- ${_link(notes[1])}\n'
      '\n'
      '  - ${_link(notes[2])}\n'
      '\n'
      '## Decisions\n'
      '\n'
      '${_sentence.replaceFirst('table in', 'list of links in')}\n'
      '\n'
      '## Later\n'
      '\n'
      'Tail.\n',
    );
  });

  test('names the list of links in the Decisions sentence under '
      '## Decisions only (A5)', () {
    const outside =
        '# T\n'
        '\n'
        'Intro: the **Decisions** table in `plan.md`.\n'
        '\n'
        '## Decisions\n'
        '\n'
        '$_sentence\n'
        '\n'
        '## Later\n'
        '\n'
        'Again the **Decisions** table in `plan.md`.\n';

    expect(
      migratedRequirements(outside, 't', const []),
      '# T\n'
      '\n'
      'Intro: the **Decisions** table in `plan.md`.\n'
      '\n'
      '## Decisions\n'
      '\n'
      '${_sentence.replaceFirst('table in', 'list of links in')}\n'
      '\n'
      '## Later\n'
      '\n'
      'Again the **Decisions** table in `plan.md`.\n',
    );
  });

  test('returns a document without bullets unchanged (A6)', () {
    const plain =
        '# T\n'
        '\n'
        'Prose only.\n'
        '\n'
        '## Decisions\n'
        '\n'
        'Settled during planning — see the plan beside this note.\n';

    expect(migratedRequirements(plain, 't', const []), plain);
  });
}
