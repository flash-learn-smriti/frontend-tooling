import 'dart:io';

import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:test/test.dart';

/// The vault's own files, read from the checkout the tests run in
/// (`tool/agentctl/`).
String _vault(String path) => File('../../$path').readAsStringSync();

const _tags = {
  'harness',
  'assertions',
  'layout',
  'scope',
  'docs',
  'async',
  'general',
};

void main() {
  group('docs/guides/testing.md', () {
    test('has a Harness pitfalls section under the size limit', () {
      final section = markdownSection(
        _vault('docs/guides/testing.md'),
        'Harness pitfalls',
      );
      expect(section, isNotNull, reason: 'add ## Harness pitfalls');
      expect(section!.length, lessThan(5000), reason: 'curate, do not grow');
      expect(section.split('\n').length, lessThanOrEqualTo(60));
      expect(section, contains('flutter_test_config.dart'));
    });
  });

  group('docs/lessons', () {
    for (final audience in lessonAudiences) {
      test('every $audience entry carries a known tag', () {
        final entries = [
          for (final l in _vault(lessonsPath(audience)).split('\n'))
            if (l.startsWith('- ')) l,
        ];
        for (final e in entries) {
          final tag = RegExp(r'^- \*\*[\d-]+\*\* · \[(\w+)\] ')
              .firstMatch(e)?[1];
          expect(_tags, contains(tag), reason: e);
        }
      });
    }

    test('the test-writer file holds no more than the cap', () {
      final entries = _vault(lessonsPath('test-writer'))
          .split('\n')
          .where((l) => l.startsWith('- '));
      expect(entries.length, lessThanOrEqualTo(24));
    });
  });
}
