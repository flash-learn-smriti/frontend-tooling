import 'dart:io';

import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/package_baselines.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

void main() {
  late Fixture f;
  late Directory origin;

  setUp(() async {
    f = await Fixture.create();
    origin = Directory.systemTemp.createTempSync('agentctl_origin_');
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
  });

  Future<void> pushDev() async {
    await Process.run('git', <String>[
      'init',
      '-q',
      '--bare',
    ], workingDirectory: origin.path);
    await f.git(<String>['remote', 'add', 'origin', origin.path]);
    await f.git(<String>['push', '-q', 'origin', 'HEAD:dev']);
    await f.git(<String>['fetch', '-q', 'origin']);
  }

  Future<void> bumpDemo() async {
    f.write(
      'packages/demo/pubspec.yaml',
      'name: demo\nversion: 0.2.0\n$kFlutterPackageDeps',
    );
    await f.git(<String>['commit', '-q', '-am', 'bump demo']);
  }

  Future<void> commitStep(String id, String pkg) async {
    f.write(
      'docs/specs/topic/chains/01-first/$id-b.md',
      stepFile2(id: id, fields: <String, String>{'packages': '[$pkg]'}),
    );
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'step $id']);
  }

  Future<Map<String, PackageBaseline>> baselines() => packageBaselines(
    f.ws,
    Plan.load(f.ws, 'topic'),
    git: GitRepository(f.ws, InfraRetry(clock: const SystemClock())),
  );

  test("reads a package's pubspec at the merge-base with origin/dev, not "
      'HEAD (A16)', () async {
    await pushDev();
    await bumpDemo();
    final Map<String, PackageBaseline> b = await baselines();
    expect(b['demo']!.version, '0.1.0');
  });

  test('falls back to HEAD without origin/dev (A16)', () async {
    await bumpDemo();
    final Map<String, PackageBaseline> b = await baselines();
    expect(b['demo']!.version, '0.2.0');
  });

  test('keys the app by its step name smriti (A16)', () async {
    await commitStep('01-02', 'smriti');
    final Map<String, PackageBaseline> b = await baselines();
    expect(b['smriti']!.version, '1.2.3+4');
  });

  test('leaves out a package with no pubspec at the base (A16)', () async {
    await pushDev();
    f.write('packages/fresh/pubspec.yaml', 'name: fresh\nversion: 0.1.0\n');
    await commitStep('01-02', 'fresh');
    final Map<String, PackageBaseline> b = await baselines();
    expect(b['demo']!.version, '0.1.0');
    expect(b, isNot(contains('fresh')));
  });
}
