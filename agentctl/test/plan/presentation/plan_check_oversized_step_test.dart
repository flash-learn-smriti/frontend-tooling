import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/presentation/plan_check.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

const String _kChain = 'docs/specs/topic/chains/01-first';

String _libFiles(int n) =>
    '[${List<String>.generate(n, (int i) => 'packages/demo/lib/f$i.dart').join(', ')}]';

String _tests(int n) => <String>[
  for (int i = 0; i < n; i++)
    '\n  - file: packages/demo/test/t${i}_test.dart\n    cases: ["case $i"]',
].join();

void main() {
  late Fixture f;

  setUp(() async {
    f = await Fixture.create()
      ..write('docs/specs/topic/plan.md', kPlan2);
  });
  tearDown(() => f.dispose());

  Future<GateResult> check({
    int libFiles = 1,
    int tests = 1,
    String tdd = 'characterize',
  }) async {
    f.write(
      '$_kChain/01-01-a.md',
      stepFile2(
        fields: <String, String>{
          'tdd': tdd,
          'stubs': '',
          'files': _libFiles(libFiles),
          'tests': _tests(tests),
        },
      ),
    );
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'plan']);
    return planCheck(
      f.ws,
      GitRepository(f.ws, InfraRetry(clock: const SystemClock())),
      'topic',
      configFiles: IoConfigFiles(f.ws.files),
    );
  }

  List<Object?> warningsOf(GateResult r) =>
      (r.data['warnings'] as List<Object?>?) ?? const <Object?>[];

  test('warns with the step id when a step lists 3 test files', () async {
    final GateResult r = await check(tests: 3);
    expect(warningsOf(r), contains(allOf(contains('01-01'), contains('test'))));
    expect(r.data['issues'], isEmpty);
    expect(r.ok, isTrue);
  });

  test('warns with the step id when a step lists 5 lib files', () async {
    final GateResult r = await check(libFiles: 5);
    expect(
      warningsOf(r),
      contains(allOf(contains('01-01'), contains('files'))),
    );
  });

  test('does not warn at 2 test files and 4 lib files', () async {
    final GateResult r = await check(tests: 2, libFiles: 4);
    expect(warningsOf(r).where((Object? w) => '$w'.contains('01-01')), isEmpty);
  });

  test('config.yaml thresholds override the defaults', () async {
    f.write(
      'tool/agentctl/config.yaml',
      'budgets:\n  step_max_test_files: 1\n  step_max_lib_files: 1\n',
    );
    final GateResult r = await check(tests: 2, libFiles: 2);
    expect(
      warningsOf(r).where((Object? w) => '$w'.contains('01-01')),
      hasLength(2),
    );
    expect(r.ok, isTrue);
  });
}
