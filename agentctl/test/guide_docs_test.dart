import 'dart:io';

import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:test/test.dart';

String _vault(String path) =>
    _kHasVault ? File('../../$path').readAsStringSync() : '';

const Set<String> _kTags = <String>{
  'harness',
  'assertions',
  'layout',
  'scope',
  'docs',
  'async',
  'general',
};

final bool _kHasVault = Directory('../../docs/lessons').existsSync();

// lint-allow: smriti/test-mirror — agent guides and lessons files, not one lib file
void main() {
  group('docs/guides/testing.md', skip: !_kHasVault, () {
    test('has a Harness pitfalls section under the size limit', () {
      final String? section = markdownSection(
        _vault('docs/guides/testing.md'),
        'Harness pitfalls',
      );
      expect(section, isNotNull, reason: 'add ## Harness pitfalls');
      expect(section!.length, lessThan(5000), reason: 'curate, do not grow');
      expect(section.split('\n').length, lessThanOrEqualTo(60));
      expect(section, contains('flutter_test_config.dart'));
    });
  });

  group('docs/lessons', skip: !_kHasVault, () {
    for (final String audience in lessonAudiences) {
      test('every $audience entry carries a known tag', () {
        final List<String> entries = <String>[
          for (final String l in _vault(lessonsPath(audience)).split('\n'))
            if (l.startsWith('- ')) l,
        ];
        for (final String e in entries) {
          final String? tag = RegExp(r'^- \*\*[\d-]+\*\* · \[(\w+)\] ')
              .firstMatch(e)?[1];
          expect(_kTags, contains(tag), reason: e);
        }
      });
    }

    for (final String audience in lessonAudiences) {
      final String text = _vault(lessonsPath(audience));
      final List<String> lines = text.split('\n');

      test('the $audience file holds no more than $lessonsFileCap entries', () {
        expect(
          lines.where((String l) => l.startsWith('- ')).length,
          lessThanOrEqualTo(lessonsFileCap),
        );
      });

      test('the $audience file holds no more than $lessonsWordCap words', () {
        final int words = text
            .split(RegExp(r'\s+'))
            .where((String w) => w.isNotEmpty)
            .length;
        expect(words, lessThanOrEqualTo(lessonsWordCap));
      });

      test('the $audience header states both caps', () {
        final String header = lines
            .takeWhile((String l) => !l.startsWith('- '))
            .join('\n');
        expect(header, contains('$lessonsFileCap entries'));
        expect(header, contains('$lessonsWordCap words'));
      });

      test('every $audience entry carries a checkable marker', () {
        final RegExp marker = RegExp(
          r'^- \*\*[\d-]+\*\* · \[\w+\] \[checkable: (yes|no)\] ',
        );
        for (final String e in lines.where((String l) => l.startsWith('- '))) {
          expect(e, matches(marker));
        }
      });
    }
  });
}
