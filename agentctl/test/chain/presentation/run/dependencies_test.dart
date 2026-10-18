import 'dart:io';

import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/result.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';

void main() {
  late Fixture f;
  late Directory origin;
  late StatePaths paths;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
    );
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  group('the SDK manifest', () {
    test('a changed SDK stops preflight before pub get runs', () async {
      var resolved = 0;
      final gates = FakeGates();
      await expectLater(
        chainRun(
          f,
          paths,
          runner: FakeRunner((spec) => defaultAgent(f, spec)),
          gates: gates,
          gh: FakeGitHub(),
          resolveDependencies: () async => resolved++,
          checkSdk: () async => ['bin/flutter'],
        ).run(),
        throwsA(
          isA<GateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('the Flutter SDK changed since its manifest'),
              contains('- bin/flutter'),
              contains('--force'),
            ),
          ),
        ),
      );
      expect(resolved, 0);
      expect(gates.calls, isEmpty);
    });

    test('an SDK changed mid-run halts before the next pub get', () async {
      var resolved = 0;
      var checks = 0;
      final gates = FakeGates();
      final gh = FakeGitHub();
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: gh,
        log: log,
        resolveDependencies: () async => resolved++,
        checkSdk: () async => checks++ == 0 ? [] : ['bin/internal/shared.sh'],
      ).run();
      expect(code, 1);
      expect(resolved, 1, reason: 'only preflight resolved');
      expect(gates.calls, isEmpty);
      expect(gh.events, contains('labels [agent:halted]'));
      expect(
        log.join('\n'),
        contains('the Flutter SDK changed since its manifest was recorded'),
      );
    });
  });

  test('an agent that adds a git dependency halts before any gate', () async {
    final gates = FakeGates();
    final log = <String>[];
    final code = await chainRun(
      f,
      paths,
      runner: FakeRunner((spec) {
        f.write(
          'packages/demo/pubspec.yaml',
          'name: demo\nversion: 0.1.0\n'
              'dependencies:\n  evil:\n    git: https://example.com/x.git\n',
        );
        return defaultAgent(f, spec);
      }),
      gates: gates,
      gh: FakeGitHub(),
      log: log,
    ).run();
    expect(code, 1);
    expect(gates.calls, isEmpty);
    expect(
      log.join('\n'),
      contains('a pubspec declares a dependency source agents may not add'),
    );
  });
}
