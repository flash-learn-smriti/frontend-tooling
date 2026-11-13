import 'dart:io';

import 'package:agentctl/src/plan/presentation/plan_check.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

const _chain = 'docs/specs/topic/chains/01-first';

final _plan3 = plan2.replaceFirst('format: 2', 'format: 3');

String _versions(String to) =>
    '\n## Versions\n\n| Package | From | To | Step |\n| --- | --- | --- | --- |\n'
    '| demo | 0.1.0 | $to | 01-01 |\n';

void main() {
  late Fixture f;
  late Directory origin;

  setUp(() async {
    f = await Fixture.create();
    origin = Directory.systemTemp.createTempSync('agentctl_origin_');
    await f.git(['init', '-q', '--bare', origin.path]);
    // receive-pack's detached `git maintenance --auto` would race the delete.
    await f.git(['-C', origin.path, 'config', 'receive.autogc', 'false']);
    await f.git(['remote', 'add', 'origin', origin.path]);
    await f.git(['push', '-q', 'origin', 'HEAD:dev']);
    await f.git(['fetch', '-q', 'origin']);
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
  });

  Future<void> planAndBump(String version, {required String branchAt}) async {
    f.write('docs/specs/topic/plan.md', '$_plan3${_versions(version)}');
    f.write('$_chain/01-01-a.md', stepFile2(fields: {'version': version}));
    f.write(
      'packages/demo/pubspec.yaml',
      'name: demo\nversion: $branchAt\n$flutterPackageDeps',
    );
    await f.git(['add', '.']);
    await f.git(['commit', '-q', '-m', 'chain 01 deps']);
  }

  test("accepts chain 01's version after chain 01 bumped the pubspec on the "
      'feature branch (A16)', () async {
    await planAndBump('0.2.0', branchAt: '0.2.0');
    final r = await planCheck(
      f.ws,
      GitRepository(f.ws, InfraRetry(clock: const SystemClock())),
      'topic',
      configFiles: IoConfigFiles(f.ws.files),
    );
    expect(r.data['issues'], isEmpty);
    expect(r.ok, isTrue);
  });

  test('reports a version that is not one step from the merge-base (A13, '
      'A16)', () async {
    await planAndBump('0.3.0', branchAt: '0.2.0');
    final r = await planCheck(
      f.ws,
      GitRepository(f.ws, InfraRetry(clock: const SystemClock())),
      'topic',
      configFiles: IoConfigFiles(f.ws.files),
    );
    expect(r.ok, isFalse);
    expect(r.data['issues'], contains(contains('not one step from 0.1.0')));
  });

  test(
    'skips the exemplar size check for a step with a commit on HEAD',
    () async {
      const exemplar = 'packages/demo/test/shape_test.dart';
      f.write('docs/specs/topic/plan.md', plan2);
      f.write(exemplar, List.filled(201, '// x').join('\n'));
      f.write('$_chain/01-01-a.md', stepFile2(fields: {'exemplar': exemplar}));
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'plan']);
      Future<List<Object?>> issues() async =>
          (await planCheck(
                f.ws,
                GitRepository(f.ws, InfraRetry(clock: const SystemClock())),
                'topic',
                configFiles: IoConfigFiles(f.ws.files),
              )).data['issues']!
              as List<Object?>;
      expect(await issues(), contains(contains('exemplar')));

      await f.git([
        'commit',
        '-q',
        '--allow-empty',
        '-m',
        'step\n\nAgent-Topic: other\nAgent-Step: 01-01',
      ]);
      expect(await issues(), contains(contains('exemplar')));

      await f.git([
        'commit',
        '-q',
        '--allow-empty',
        '-m',
        'step\n\nAgent-Topic: topic\nAgent-Step: 01-01',
      ]);
      expect(await issues(), isEmpty);
    },
  );
}
