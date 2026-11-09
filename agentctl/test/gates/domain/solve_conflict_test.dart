import 'package:agentctl/src/gates/domain/solve_conflict.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

const _failed =
    'Because b depends on path >=1.8.0 <1.9.2 and demo depends on path '
    '^1.9.2, version solving failed.';

Workspace _ws() => Workspace('/w', RecordingShell(), files: MemoryFileStore());

String? _report(Workspace ws, String output) =>
    solveConflict(ws, dir: 'packages/demo', names: ['path'], output: output);

void main() {
  test('is null, and the text not unresolvable, for output without '
      'version solving failed (A5)', () {
    const out = 'Resolving dependencies...\nGot socket error 503';
    expect(unresolvable(out), isFalse);
    expect(_report(_ws(), out), isNull);
    expect(unresolvable(_failed), isTrue);
  });

  test("lists each other member's pubspec that names the package with its "
      "constraint, not the failing package's own (A5)", () {
    final ws = _ws()
      ..write(
        'pubspec.yaml',
        'workspace:\n  - packages/demo\n  - packages/b\n  - packages/c\n'
            '  - packages/d\ndependency_overrides:\n  analyzer: ^13.3.0\n',
      )
      ..write(
        'packages/b/pubspec.yaml',
        'dependencies:\n  path: ">=1.8.0 <1.9.2"\n',
      )
      ..write('packages/c/pubspec.yaml', 'dev_dependencies:\n  path: ^1.9.0\n')
      ..write('packages/d/pubspec.yaml', 'a: [\n')
      ..write('packages/demo/pubspec.yaml', 'dependencies:\n  path: ^1.8.0\n');
    expect(
      _report(ws, 'Resolving dependencies...\n$_failed'),
      'version solving failed (a plan defect, not an outage)\n'
      'Other pubspecs that list path:\n'
      '- packages/b/pubspec.yaml: path >=1.8.0 <1.9.2\n'
      '- packages/c/pubspec.yaml: path ^1.9.0\n'
      'pub:\n'
      '$_failed',
    );
  });

  test("lists the root pubspec's dependency_overrides entry (A5)", () {
    final ws = _ws()
      ..write(
        'pubspec.yaml',
        'workspace:\n  - packages/demo\ndependency_overrides:\n'
            '  path: ^1.9.0\n',
      );
    expect(
      _report(ws, _failed),
      'version solving failed (a plan defect, not an outage)\n'
      'Other pubspecs that list path:\n'
      '- pubspec.yaml dependency_overrides: path ^1.9.0\n'
      'pub:\n'
      '$_failed',
    );
  });

  test('says the conflict is transitive when no other pubspec lists the '
      'names (A5)', () {
    expect(
      _report(_ws(), _failed),
      'version solving failed (a plan defect, not an outage)\n'
      'No other pubspec lists path; the conflict is transitive: '
      "see pub's output.\n"
      'pub:\n'
      '$_failed',
    );
  });

  test("carries pub's output from its first Because line to the end, at "
      'most 40 lines (A5)', () {
    final output = [
      'Resolving dependencies...',
      'Because first, version solving failed.',
      for (var i = 2; i <= 60; i++) 'line $i',
    ].join('\n');
    final report = _report(_ws(), output)!;
    expect(
      report,
      contains('pub:\nBecause first, version solving failed.\nline 2\n'),
    );
    expect(report, isNot(contains('Resolving dependencies')));
    expect(report, contains('line 40'));
    expect(report, isNot(contains('line 41')));
  });

  test("carries pub's last 15 lines when no line starts with Because (A5)", () {
    final output = [
      for (var i = 1; i <= 20; i++) 'row $i',
      'version solving failed.',
    ].join('\n');
    final report = _report(_ws(), output)!;
    expect(report, contains('\nrow 7\n'));
    expect(report, isNot(contains('row 6\n')));
    expect(report, endsWith('version solving failed.'));
  });
}
