import 'package:test/test.dart';
import 'package:ws_runner/src/agents/generated_blocks.dart';

void main() {
  group('replaceGeneratedBlocks', () {
    test('replaces the body of one block and keeps the text around it', () {
      const String text =
          'before\n<!-- generated:map -->\nold\n<!-- /generated -->\nafter';

      expect(
        replaceGeneratedBlocks(text, <String, List<String>>{
          'map': <String>['new1', 'new2'],
        }),
        equals(
          'before\n<!-- generated:map -->\nnew1\nnew2\n<!-- /generated -->\nafter',
        ),
      );
    });

    test('an empty block body removes every line between the markers', () {
      const String text =
          'a\n<!-- generated:map -->\nx\ny\n<!-- /generated -->';

      expect(
        replaceGeneratedBlocks(text, <String, List<String>>{'map': <String>[]}),
        equals('a\n<!-- generated:map -->\n<!-- /generated -->'),
      );
    });

    test('keeps the opening marker line exactly as written', () {
      const String text =
          '  <!-- generated:map -->  \nold\n<!-- /generated -->';

      expect(
        replaceGeneratedBlocks(text, <String, List<String>>{
          'map': <String>['new'],
        }),
        equals('  <!-- generated:map -->  \nnew\n<!-- /generated -->'),
      );
    });

    test('replaces several blocks in the order they appear', () {
      const String text =
          '<!-- generated:deps -->\nd\n<!-- /generated -->\n'
          'middle\n'
          '<!-- generated:map -->\nm\n<!-- /generated -->';

      expect(
        replaceGeneratedBlocks(text, <String, List<String>>{
          'map': <String>['M'],
          'deps': <String>['D'],
        }),
        equals(
          '<!-- generated:deps -->\nD\n<!-- /generated -->\n'
          'middle\n'
          '<!-- generated:map -->\nM\n<!-- /generated -->',
        ),
      );
    });

    test('keeps a trailing newline of the text', () {
      expect(
        replaceGeneratedBlocks('x\n', <String, List<String>>{}),
        equals('x\n'),
      );
    });

    test('marker names must be lowercase letters to count as a marker', () {
      expect(
        replaceGeneratedBlocks(
          '<!-- generated:Map -->\nkept\n',
          <String, List<String>>{},
        ),
        equals('<!-- generated:Map -->\nkept\n'),
      );
    });

    test('throws when a marker names a block that is not expected', () {
      expect(
        () => replaceGeneratedBlocks(
          '<!-- generated:foo -->\n<!-- /generated -->',
          <String, List<String>>{'map': <String>[]},
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'unknown generated:foo block',
          ),
        ),
      );
    });

    test('throws when the same block is opened twice', () {
      expect(
        () => replaceGeneratedBlocks(
          '<!-- generated:map -->\n<!-- /generated -->\n'
          '<!-- generated:map -->\n<!-- /generated -->',
          <String, List<String>>{'map': <String>[]},
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'generated:map block appears twice',
          ),
        ),
      );
    });

    test('throws when a block opens inside another open block', () {
      expect(
        () => replaceGeneratedBlocks(
          '<!-- generated:map -->\n<!-- generated:deps -->\n'
          '<!-- /generated -->',
          <String, List<String>>{'map': <String>[], 'deps': <String>[]},
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'generated:deps opened inside generated:map',
          ),
        ),
      );
    });

    test('throws on a closing marker without an open block', () {
      expect(
        () => replaceGeneratedBlocks(
          'text\n<!-- /generated -->',
          <String, List<String>>{},
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            '`<!-- /generated -->` without its marker',
          ),
        ),
      );
    });

    test('throws when the last block is never closed', () {
      expect(
        () => replaceGeneratedBlocks(
          'x\n<!-- generated:map -->\nbody',
          <String, List<String>>{'map': <String>[]},
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'generated:map block is not closed',
          ),
        ),
      );
    });

    test('throws when an expected block is missing from the text', () {
      expect(
        () => replaceGeneratedBlocks(
          '<!-- generated:map -->\n<!-- /generated -->',
          <String, List<String>>{'map': <String>[], 'deps': <String>[]},
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'missing generated:deps block',
          ),
        ),
      );
    });

    test('throws for a text with no markers when blocks are expected', () {
      expect(
        () => replaceGeneratedBlocks('plain', <String, List<String>>{
          'map': <String>[],
        }),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'missing generated:map block',
          ),
        ),
      );
    });
  });

  group('generatedBlockLines', () {
    test('returns the body lines with their indentation and no markers', () {
      const String text =
          'a\n<!-- generated:map -->\n  x\ny\n<!-- /generated -->\nb';

      expect(generatedBlockLines(text, 'map'), equals(<String>['  x', 'y']));
    });

    test('returns an empty list for a block with no body', () {
      const String text = '<!-- generated:map -->\n<!-- /generated -->';

      expect(generatedBlockLines(text, 'map'), equals(<String>[]));
    });

    test('keeps a marker-looking line inside the body as content', () {
      const String text =
          '<!-- generated:map -->\n<!-- generated:deps -->\n'
          '<!-- /generated -->';

      expect(
        generatedBlockLines(text, 'map'),
        equals(<String>['<!-- generated:deps -->']),
      );
    });

    test('returns null when the named block is absent', () {
      const String text = '<!-- generated:deps -->\n<!-- /generated -->';

      expect(generatedBlockLines(text, 'map'), isNull);
    });

    test('returns null when the named block is never closed', () {
      const String text = '<!-- generated:map -->\nbody';

      expect(generatedBlockLines(text, 'map'), isNull);
    });

    test('matches the block name exactly, not as a prefix', () {
      const String text = '<!-- generated:mapx -->\nbody\n<!-- /generated -->';

      expect(generatedBlockLines(text, 'map'), isNull);
    });
  });
}
