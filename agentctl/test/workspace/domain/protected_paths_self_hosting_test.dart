import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/di/chain_run_root.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart';
import 'package:agentctl/src/workspace/domain/protected_paths.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../_fixture.dart';

const String _kFlagOn = '---\nself_hosting: true\n---\n# Topic\n';

void main() {
  late Fixture f;
  late Directory state;

  setUp(() async {
    f = await Fixture.create();
    state = Directory.systemTemp.createTempSync('agentctl_paths_state_');
    f
      ..write('tool/agentctl/lib/x.dart', 'int x = 0;\n')
      ..write('tool/agentctl/analysis_options.yaml', 'a: 1\n')
      ..write('tool/setup/x.sh', 'echo 1\n')
      ..write('tool/check_import_boundaries.sh', 'echo 1\n')
      ..write('justfile', 'default:\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'tooling']);
  });
  tearDown(() {
    f.dispose();
    state.deleteSync(recursive: true);
  });

  Future<void> commitFlag() async {
    f.write('docs/specs/topic/requirements.md', _kFlagOn);
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'flag']);
  }

  group('isProtectedPath', () {
    test('exempts tool/agentctl files only under the flag (A8)', () {
      const List<String> paths = <String>[
        'tool/agentctl/lib/x.dart',
        'tool/agentctl/prompts/implementer.md',
        'tool/agentctl/pubspec.yaml',
      ];
      for (final String path in paths) {
        expect(isProtectedPath(path), isTrue, reason: path);
        expect(isProtectedPath(path, selfHosting: true), isFalse, reason: path);
      }
    });

    test('keeps agentctl config, boundary script and justfile protected under the flag (A8)', () {
      for (final String path in <String>[
        'tool/agentctl/analysis_options.yaml',
        'tool/check_import_boundaries.sh',
        'tool/agentctl_trusted.sh',
        'tool/setup/x.sh',
        'justfile',
        'docs/home.md',
      ]) {
        expect(isProtectedPath(path, selfHosting: true), isTrue, reason: path);
      }
    });
  });

  group('protectedChanges', () {
    test('under the flag ignores a modified and an untracked file in '
        'tool/agentctl (A8)', () async {
      f
        ..write('tool/agentctl/lib/x.dart', 'int x = 1;\n')
        ..write('tool/agentctl/lib/new.dart', 'int y = 1;\n');
      expect(
        await Repo(
          f.ws,
          environment: const <String, String>{},
          git: gitFor(f.ws),
        ).protectedChanges(selfHosting: true),
        isEmpty,
      );
    });

    test('under the flag reports tool/agentctl/analysis_options.yaml and a '
        'tool/setup file (A8)', () async {
      f
        ..write('tool/agentctl/analysis_options.yaml', 'a: 2\n')
        ..write('tool/setup/x.sh', 'echo 2\n')
        ..write('tool/agentctl/lib/x.dart', 'int x = 1\n');
      final List<String> changed = await Repo(
        f.ws,
        environment: const <String, String>{},
        git: gitFor(f.ws),
      ).protectedChanges(selfHosting: true);
      expect(changed, hasLength(2));
      expect(
        changed,
        orderedEquals(<dynamic>[
          contains('tool/agentctl/analysis_options.yaml'),
          contains('tool/setup/x.sh'),
        ]),
      );
    });

    test('(guard) protectedChanges without the flag reports a modified '
        'tool/agentctl file (A28)', () async {
      f.write('tool/agentctl/lib/x.dart', 'int x = 1;\n');
      final List<String> changed = await Repo(
        f.ws,
        environment: const <String, String>{},
        git: gitFor(f.ws),
      ).protectedChanges();
      expect(changed, <Matcher>[contains('tool/agentctl/lib/x.dart')]);
    });
  });

  group('run-chain startup', () {
    Future<Object?> run() async {
      try {
        await runChainCommand(
          f.ws,
          'topic',
          1,
          paths: StatePaths(
            p.join(state.path, 'topic'),
            files: const IoFileStore(),
          ),
          machineLockPath: p.join(state.path, 'machine.lock'),
          host: const MapHostEnvironment(<String, String>{}),
        );
      } on GateError catch (e) {
        return e;
      }
      return null;
    }

    Matcher protectedError(Matcher files) => isA<GateError>().having(
      (GateError e) => e.message,
      'message',
      allOf(startsWith('protected paths differ from HEAD'), files),
    );

    test('run-chain reads the flag from HEAD before its startup protected '
        'check (A8)', () async {
      await commitFlag();
      f.write('tool/agentctl/lib/x.dart', 'int x = 1;\n');
      expect(
        await run(),
        isNot(protectedError(anything)),
        reason: 'the committed flag opens tool/agentctl',
      );

      await f.git(<String>['reset', '-q', '--hard', 'HEAD~1']);
      f
        ..write('tool/agentctl/lib/x.dart', 'int x = 1;\n')
        ..write('docs/specs/topic/requirements.md', _kFlagOn);
      final Object? error = await run();
      expect(
        error,
        protectedError(
          allOf(
            contains('tool/agentctl/lib/x.dart'),
            contains('docs/specs/topic/requirements.md'),
          ),
        ),
      );
    });
  });
}
