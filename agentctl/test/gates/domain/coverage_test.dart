import 'dart:convert';

import 'package:agentctl/src/gates/domain/coverage.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

const _pkg = 'tool/agentctl';
const _lcovPath = '/w/$_pkg/coverage/lcov.info';

String _events(List<Map<String, Object?>> events) =>
    events.map(jsonEncode).join('\n');

List<Map<String, Object?>> _tests(List<String> results) => [
  {
    'type': 'suite',
    'suite': {'id': 0, 'path': '/w/$_pkg/test/a_test.dart'},
  },
  for (final (i, result) in results.indexed) ...[
    {
      'type': 'testStart',
      'test': {'id': i + 1, 'name': 'case $i', 'suiteID': 0},
    },
    {'type': 'testDone', 'testID': i + 1, 'result': result},
  ],
];

String _lcov(int hit, int executable) {
  final lines = [
    for (var i = 1; i <= executable; i++) 'DA:$i,${i <= hit ? 1 : 0}',
  ];
  return 'SF:lib/a.dart\n${lines.join('\n')}\nend_of_record\n';
}

bool _dartTest(String exe, List<String> a) =>
    exe == 'dart' && a.first == 'test';

void main() {
  late MemoryFileStore files;
  late RecordingShell shell;
  late Workspace ws;

  setUp(() {
    files = MemoryFileStore(
      files: {'/w/$_pkg/pubspec.yaml': 'name: agentctl\n'},
    );
    shell = RecordingShell();
    ws = Workspace('/w', shell, files: files);
  });

  void passingRun({bool writeLcov = true}) {
    shell.onCall(_dartTest, (_) {
      if (writeLcov) files.write(_lcovPath, _lcov(8901, 10026));
      return ProcResult(0, _events(_tests(['success'])), '');
    });
  }

  test("measureCoverage runs the package's tests with coverage and reads the "
      'lcov they wrote (A9)', () async {
    passingRun();
    final r = await measureCoverage(ws, _pkg);
    expect(shell.calls, hasLength(1));
    expect(shell.calls.single.$1, 'dart');
    expect(
      shell.calls.single.$2,
      contains('--coverage-path=coverage/lcov.info'),
    );
    expect(shell.cwds.single, '/w/$_pkg');
    expect(r.ok, isTrue);
    expect(r.data['hit'], 8901);
  });

  test(
    "a passing run is ok with summary 'tool/agentctl line coverage 88.7% "
    "(8901/10026 lines)' and data percent, hit and executable (A9)",
    () async {
      passingRun();
      final r = await measureCoverage(ws, _pkg);
      expect(r.gate, 'coverage');
      expect(r.ok, isTrue);
      expect(r.summary, 'tool/agentctl line coverage 88.7% (8901/10026 lines)');
      expect(r.data['percent'], 88.7);
      expect(r.data['hit'], 8901);
      expect(r.data['executable'], 10026);
    },
  );

  test(
    'an lcov left by an earlier run is deleted before the tests run (A9)',
    () async {
      files.write(_lcovPath, _lcov(1, 1));
      var leftAtRun = true;
      shell.onCall(_dartTest, (_) {
        leftAtRun = files.exists(_lcovPath);
        return ProcResult(0, _events(_tests(['success'])), '');
      });
      final r = await measureCoverage(ws, _pkg);
      expect(leftAtRun, isFalse);
      expect(r.ok, isFalse);
      expect(r.summary, '$_pkg: no coverage/lcov.info written');
    },
  );

  test('a failing run is not ok and names how many tests failed, with no '
      'percentage (A9)', () async {
    shell.onCall(_dartTest, (_) {
      files.write(_lcovPath, _lcov(8901, 10026));
      return ProcResult(1, _events(_tests(['failure', 'error'])), '');
    });
    final r = await measureCoverage(ws, _pkg);
    expect(r.ok, isFalse);
    expect(r.summary, '$_pkg: 2 failing tests');
    expect(r.data.containsKey('percent'), isFalse);
  });

  test("a passing run that writes no lcov is not ok with summary "
      "'<packageDir>: no coverage/lcov.info written' (A9)", () async {
    passingRun(writeLcov: false);
    final r = await measureCoverage(ws, _pkg);
    expect(r.ok, isFalse);
    expect(r.summary, 'tool/agentctl: no coverage/lcov.info written');
  });
}
