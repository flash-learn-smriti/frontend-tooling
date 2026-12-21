import 'package:agentctl/src/plan/domain/entities/dep_entry.dart';
import 'package:test/test.dart';

void main() {
  group('DepEntry', () {
    test(
      'parses collection:^1.19.0 into a name and a constraint, not dev (A10)',
      () {
        final DepEntry? e = DepEntry.parse('collection:^1.19.0');
        expect(e, isNotNull);
        expect(e!.name, 'collection');
        expect(e.constraint, '^1.19.0');
        expect(e.dev, isFalse);
      },
    );

    test('parses dev:mocktail:^1.0.0 and a bare dev:fuzz_support as dev entries (A10)', () {
      final DepEntry withConstraint = DepEntry.parse('dev:mocktail:^1.0.0')!;
      expect(withConstraint.name, 'mocktail');
      expect(withConstraint.constraint, '^1.0.0');
      expect(withConstraint.dev, isTrue);

      final DepEntry bare = DepEntry.parse('dev:fuzz_support')!;
      expect(bare.name, 'fuzz_support');
      expect(bare.constraint, isNull);
      expect(bare.dev, isTrue);
    });

    test('parses a range and any as constraints (A10)', () {
      expect(
        DepEntry.parse('collection:>=1.0.0 <2.0.0')?.constraint,
        '>=1.0.0 <2.0.0',
      );
      expect(DepEntry.parse('collection:any')?.constraint, 'any');
    });

    test('returns null for path, git and hosted sources and the override: prefix (A10)', () {
      expect(DepEntry.parse('foo:{path: ../foo}'), isNull);
      expect(DepEntry.parse('foo:{git: https://x}'), isNull);
      expect(DepEntry.parse('foo:{hosted: https://x}'), isNull);
      expect(DepEntry.parse('override:foo:1.0.0'), isNull);
    });

    test(
      'returns null for an invalid name or an unparsable constraint (A10)',
      () {
        expect(DepEntry.parse('Foo'), isNull);
        expect(DepEntry.parse('my-pkg'), isNull);
        expect(DepEntry.parse('1abc'), isNull);
        expect(DepEntry.parse('collection:^1.x'), isNull);
        expect(DepEntry.parse('collection:'), isNull);
      },
    );

    test('descriptor keeps dev: and gives a bare name any (A1)', () {
      expect(
        const DepEntry(name: 'fuzz_support', dev: true).descriptor,
        'dev:fuzz_support:any',
      );
      expect(const DepEntry(name: 'design').descriptor, 'design:any');
      expect(
        const DepEntry(name: 'collection', constraint: '^1.19.0').descriptor,
        'collection:^1.19.0',
      );
    });
  });
}
