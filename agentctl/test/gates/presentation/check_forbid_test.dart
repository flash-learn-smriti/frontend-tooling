import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/check_gate.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

const _pattern = r'pumpAndSettle\\(';
const _line = 'await tester.pumpAndSettle();\n';
const _integration = 'packages/demo/integration_test/a_test.dart';
const _unit = 'packages/demo/test/answer_01_01_test.dart';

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
      stepFile(id: '01-01', extra: '$key: ["$_pattern"]\n'),
    );
    await f.git(['commit', '-qam', 'forbid']);
    f.write(path, 'void main() {\n  $_line}\n');
    await f.git(['add', '.']);
    await f.git([
      'commit',
      '-q',
      '-m',
      'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
    ]);
    final ctx = await StepContext.load(
      f.ws,
      'topic',
      '01-01',
      git: gitFor(f.ws),
    );
    final r = await check(ctx, configFiles: IoConfigFiles(f.ws.files));
    return (r.data['forbidden'] as List).cast<Object?>();
  }

  test(
    'forbid_tests matches a line added under integration_test (A12)',
    () async {
      final hits = await forbiddenAfterAdding(
        _integration,
        key: 'forbid_tests',
      );
      expect(hits, [contains('pumpAndSettle')]);
    },
  );

  test(
    'forbid alone ignores a line added under integration_test (A12)',
    () async {
      final hits = await forbiddenAfterAdding(_integration, key: 'forbid');
      expect(hits, isEmpty);
    },
  );

  test('forbid_tests still matches a line added under test', () async {
    final hits = await forbiddenAfterAdding(_unit, key: 'forbid_tests');
    expect(hits, [contains('pumpAndSettle')]);
  });
}
