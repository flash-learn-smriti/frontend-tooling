import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/check_gate.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

const String _kPattern = r'pumpAndSettle\\(';
const String _kLine = 'await tester.pumpAndSettle();\n';
const String _kIntegration = 'packages/demo/integration_test/a_test.dart';
const String _kUnit = 'packages/demo/test/answer_01_01_test.dart';

void main() {
  late Fixture f;
  setUp(() async {
    f = await Fixture.create();
  });
  tearDown(() => f.dispose());

  Future<List<Object?>> forbiddenAfterAdding(
    String path, {
    required String key,
  }) async {
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile(id: '01-01', extra: '$key: ["$_kPattern"]\n'),
    );
    await f.git(<String>['commit', '-qam', 'forbid']);
    f.write(path, 'void main() {\n  $_kLine}\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>[
      'commit',
      '-q',
      '-m',
      'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
    ]);
    final StepContext ctx = await StepContext.load(
      f.ws,
      'topic',
      '01-01',
      git: gitFor(f.ws),
    );
    final GateResult r = await check(
      ctx,
      configFiles: IoConfigFiles(f.ws.files),
    );
    return (r.data['forbidden']! as List<dynamic>).cast<Object?>();
  }

  test(
    'forbid_tests matches a line added under integration_test (A12)',
    () async {
      final List<Object?> hits = await forbiddenAfterAdding(
        _kIntegration,
        key: 'forbid_tests',
      );
      expect(hits, <Matcher>[contains('pumpAndSettle')]);
    },
  );

  test(
    'forbid alone ignores a line added under integration_test (A12)',
    () async {
      final List<Object?> hits = await forbiddenAfterAdding(
        _kIntegration,
        key: 'forbid',
      );
      expect(hits, isEmpty);
    },
  );

  test('forbid_tests still matches a line added under test', () async {
    final List<Object?> hits = await forbiddenAfterAdding(
      _kUnit,
      key: 'forbid_tests',
    );
    expect(hits, <Matcher>[contains('pumpAndSettle')]);
  });
}
