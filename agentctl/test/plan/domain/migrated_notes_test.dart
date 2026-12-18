import 'dart:math';

import 'package:agentctl/src/plan/domain/entities/migrated_note.dart';
import 'package:agentctl/src/plan/domain/entities/old_entry.dart';
import 'package:agentctl/src/plan/domain/migrated_notes.dart';
import 'package:test/test.dart';

OldEntry bullet(String id, String text) =>
    OldEntry(id: id, text: text, start: 0, end: 1);

OldEntry row(String id, String topic, String text) =>
    OldEntry(id: id, topic: topic, text: text, start: 0, end: 1);

void main() {
  test("a bullet's note is named, filled and linked exactly as A1 shows "
      '(A1)', () {
    final MigratedNote note = migratedNote(
      't',
      bullet('A1', 'Given a deck, when it opens,\nthen the cards show.'),
    );

    expect(note.name, 'a1_given_a_deck');
    expect(note.title, 'Given a deck');
    expect(
      note.content,
      '---\n'
      'tags:\n'
      '  - spec-note\n'
      'topic: t\n'
      'kind: behaviour\n'
      'id: A1\n'
      '---\n'
      '# A1 · Given a deck\n'
      '\n'
      'Given a deck, when it opens,\n'
      'then the cards show.\n',
    );
    expect(
      noteLink('t', note),
      '[[specs/t/notes/a1_given_a_deck|A1 — Given a deck]]',
    );
    expect(
      migratedNote('t', bullet('A2', 'Then it saves.')).title,
      'Then it saves',
    );
  });

  test("a row's note takes its title from the topic cell and its body from "
      'the decision (A3)', () {
    final MigratedNote d1 = migratedNote(
      't',
      row('D1', 'Scope', 'Only the command. *(planner)*'),
    );
    final MigratedNote d2 = migratedNote(
      't',
      row('D2', 'Links', 'Keep [[planning|guide]] and `a|b`. (user)'),
    );

    expect(d1.name, 'd1_scope');
    expect(d1.title, 'Scope');
    expect(
      d1.content,
      '---\n'
      'tags:\n'
      '  - spec-note\n'
      'topic: t\n'
      'kind: decision\n'
      'id: D1\n'
      '---\n'
      '# D1 · Scope\n'
      '\n'
      'Only the command. *(planner)*\n',
    );
    expect(noteLink('t', d1), '[[specs/t/notes/d1_scope|D1 — Scope]]');
    expect(d2.name, 'd2_links');
    expect(
      d2.content,
      endsWith('\nKeep [[planning|guide]] and `a|b`. (user)\n'),
    );
    expect(noteLink('t', d2), '[[specs/t/notes/d2_links|D2 — Links]]');
  });

  test("a bullet's title is up to six words before a comma, "
      'without markup or trailing punctuation (A1)', () {
    String title(String text) => migratedNote('t', bullet('A1', text)).title;

    expect(title('**Given** a `deck`, when it opens'), 'Given a deck');
    expect(
      title('one two three four five six seven eight'),
      'one two three four five six',
    );
    expect(title('Then it saves.'), 'Then it saves');
    expect(title('see [[a|b]] and [[c]]'), 'see b and c');
    expect(
      title('Given a\ndeck when\nit opens now ok'),
      'Given a deck when it opens',
    );
    expect(title('what a #tag^1 [x]?!'), 'what a tag1 x');
  });

  test('a struck-through bullet and row lose ~~ in the title only (A2)', () {
    final MigratedNote b = migratedNote(
      't',
      bullet('A5', '~~Given no id, when called~~\n~~once, stored~~'),
    );
    final MigratedNote r = migratedNote(
      't',
      row('D1', '~~Secret~~', '~~text~~'),
    );

    expect(b.name, 'a5_given_no_id');
    expect(b.title, 'Given no id');
    expect(
      b.content,
      endsWith('\n~~Given no id, when called~~\n~~once, stored~~\n'),
    );
    expect(r.name, 'd1_secret');
    expect(r.title, 'Secret');
    expect(r.content, endsWith('# D1 · Secret\n\n~~text~~\n'));
  });

  test('a title with no letter or digit is the id, and an empty slug names '
      'the file by the id alone (A1)', () {
    final MigratedNote markup = migratedNote('t', bullet('A5', '**`` `**'));
    final MigratedNote bengali = migratedNote(
      't',
      bullet('A5', 'বাংলা শিরোনাম'),
    );

    expect(markup.title, 'A5');
    expect(markup.name, 'a5');
    expect(markup.content, contains('\n# A5 · A5\n\n**`` `**\n'));
    expect(noteLink('t', markup), '[[specs/t/notes/a5|A5 — A5]]');
    expect(bengali.title, 'বাংলা শিরোনাম');
    expect(bengali.name, 'a5');
  });

  test('over 200 seeded random titles the slug is lower snake case of at '
      'most six parts (A1)', () {
    final Random random = Random(17);
    const String alphabet = 'abcXYZ019 `*-é  ';
    final RegExp slugShape = RegExp(r'^([a-z0-9]+(_[a-z0-9]+){0,5})?$');
    for (int i = 0; i < 200; i++) {
      final String title = String.fromCharCodes(
        List<int>.generate(
          random.nextInt(40),
          (_) => alphabet.runes.elementAt(random.nextInt(alphabet.length)),
        ),
      );
      final MigratedNote note = migratedNote('t', row('D1', title, 'body'));

      expect(note.name, startsWith('d1'), reason: title);
      final String slug = note.name == 'd1' ? '' : note.name.substring(3);
      expect(note.name == 'd1' || note.name.startsWith('d1_'), isTrue);
      expect(slugShape.hasMatch(slug), isTrue, reason: '"$title" -> $slug');
    }
  });
}
