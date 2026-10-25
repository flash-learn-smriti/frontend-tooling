import 'package:agentctl/src/spec.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:test/test.dart';

import 'support/recording_shell.dart';

void main() {
  group('frontmatterNumber', () {
    test('frontmatterNumber reads coverage_floor: 88.7 as 88.7 and 90 as 90.0 (A4)', () {
      expect(
        frontmatterNumber(
          '---\ncoverage_floor: 88.7\n---\n# x\n',
          'coverage_floor',
        ),
        88.7,
      );
      expect(
        frontmatterNumber(
          '---\ncoverage_floor: 90\n---\n# x\n',
          'coverage_floor',
        ),
        90.0,
      );
    });

    test('an absent key, a quoted value or a word reads as null (A4)', () {
      expect(
        frontmatterNumber('---\ntopic: t\n---\n', 'coverage_floor'),
        isNull,
      );
      expect(
        frontmatterNumber(
          '---\ncoverage_floor: "88.7"\n---\n',
          'coverage_floor',
        ),
        isNull,
      );
      expect(
        frontmatterNumber('---\ncoverage_floor: high\n---\n', 'coverage_floor'),
        isNull,
      );
    });

    test('a key outside the leading frontmatter reads as null (A4)', () {
      expect(
        frontmatterNumber(
          '---\ntopic: t\n---\ncoverage_floor: 88.7\n',
          'coverage_floor',
        ),
        isNull,
      );
    });

    test('a number with a bare dot, 1. or .5, reads as null (A4)', () {
      expect(
        frontmatterNumber('---\ncoverage_floor: 1.\n---\n', 'coverage_floor'),
        isNull,
      );
      expect(
        frontmatterNumber('---\ncoverage_floor: .5\n---\n', 'coverage_floor'),
        isNull,
      );
    });
  });

  test("coverageFloorOf reads docs/specs/<topic>/requirements.md's coverage_floor, and is null without the file or the key (A4)", () {
    final ws = Workspace('/w', RecordingShell(), files: MemoryFileStore());
    expect(coverageFloorOf(ws, 't'), isNull);
    ws.write('docs/specs/t/requirements.md', '---\ntopic: t\n---\n# x\n');
    expect(coverageFloorOf(ws, 't'), isNull);
    ws.write(
      'docs/specs/t/requirements.md',
      '---\ncoverage_floor: 88.7\n---\n# x\n',
    );
    expect(coverageFloorOf(ws, 't'), 88.7);
  });
}
