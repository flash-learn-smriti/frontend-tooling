import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/agent_tools.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_host_environment.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/recording_shell.dart';

String _events(List<(String, bool, String)> tests) => [
  {
    'type': 'suite',
    'suite': {'id': 0, 'path': 'test/a_test.dart'},
  },
  for (final (i, (name, ok, error)) in tests.indexed) ...[
    {
      'type': 'testStart',
      'test': {'id': i + 1, 'name': name, 'suiteID': 0},
    },
    if (!ok) {'type': 'error', 'testID': i + 1, 'error': error},
    {'type': 'testDone', 'testID': i + 1, 'result': ok ? 'success' : 'failure'},
  ],
].map(jsonEncode).join('\n');

void main() {
  late Directory dir;
  late RecordingShell shell;
  late Workspace ws;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agent_tools_');
    shell = RecordingShell();
    ws = Workspace(dir.path, shell, files: const IoFileStore())
      ..write('packages/demo/pubspec.yaml', 'name: demo\n$flutterPackageDeps')
      ..write(
        'packages/other/pubspec.yaml',
        'name: other\n$flutterPackageDeps',
      );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  group('t', () {
    test(
      'runs each package\'s files there and reports only failures',
      () async {
        shell.on(
          (exe, args) => exe == 'flutter',
          ProcResult(
            1,
            _events([
              ('passes', true, ''),
              ('fails', false, 'Expected: 3\n  Actual: 2\n${'#trace\n' * 40}'),
            ]),
            '',
          ),
        );
        final r = await testFiles(ws, [
          'packages/demo/test/a_test.dart',
          'packages/other/test/b_test.dart',
        ]);
        expect(r.ok, isFalse);
        expect(shell.calls.map((c) => c.$2.last), [
          'test/a_test.dart',
          'test/b_test.dart',
        ]);
        expect(r.data['passed'], 2);
        final failing = r.data['failing']! as List;
        expect(failing, hasLength(2));
        final first = failing.first as String;
        expect(first, startsWith('packages/demo/test/a_test.dart: fails'));
        expect(first, contains('Expected: 3'));
        expect(first.split('\n'), hasLength(10));
        expect(first, endsWith('… 34 more lines'));
      },
    );

    test('passes when every test does', () async {
      shell.on(
        (exe, args) => exe == 'flutter',
        ProcResult(0, _events([('passes', true, '')]), ''),
      );
      final r = await testFiles(ws, ['packages/demo/test/a_test.dart']);
      expect(r.ok, isTrue);
      expect(r.summary, '1 passed');
    });

    test('rejects a path that is not a test file of a package', () async {
      expect(
        () => testFiles(ws, ['packages/demo/test/']),
        throwsA(
          isA<GateError>().having(
            (e) => e.message,
            'message',
            contains('not a package test file'),
          ),
        ),
      );
    });

    test('rejects an empty list of test files', () async {
      expect(
        () => testFiles(ws, <String>[]),
        throwsA(
          isA<GateError>().having(
            (e) => e.message,
            'message',
            contains('name the test files'),
          ),
        ),
      );
    });
  });

  group('gen', () {
    test('runs build_runner and gen-l10n in one package only', () async {
      ws
        ..write(
          'packages/demo/pubspec.yaml',
          'name: demo\ndev_dependencies:\n  build_runner: any\n',
        )
        ..write('packages/demo/l10n.yaml', 'arb-dir: lib/l10n\n');
      final r = await generate(ws, 'demo', host: const MapHostEnvironment({}));
      expect(r.ok, isTrue);
      expect(shell.calls.map((c) => '${c.$1} ${c.$2.take(3).join(' ')}'), [
        'dart run build_runner build',
        'flutter gen-l10n',
      ]);
    });

    test('forwards ENV from the host to the generator', () async {
      ws.write(
        'packages/demo/pubspec.yaml',
        'name: demo\ndev_dependencies:\n  build_runner: any\n',
      );
      await generate(ws, 'demo', host: const MapHostEnvironment({'ENV': 'qa'}));
      expect(shell.calls.first.$2.join(' '), contains('env/.env.qa'));
    });

    test('reports only the error lines of a failed build', () async {
      ws.write(
        'packages/demo/pubspec.yaml',
        'name: demo\ndev_dependencies:\n  build_runner: any\n',
      );
      shell.on(
        (exe, args) => exe == 'dart',
        ProcResult(
          1,
          '${'[INFO] noise\n' * 50}[SEVERE] x.dart: bad annotation\n',
          '',
        ),
      );
      final r = await generate(ws, 'demo', host: const MapHostEnvironment({}));
      expect(r.ok, isFalse);
      expect(r.data['errors'], ['[SEVERE] x.dart: bad annotation']);
    });

    test('a package with nothing to generate is a no-op', () async {
      final r = await generate(ws, 'other', host: const MapHostEnvironment({}));
      expect(r.ok, isTrue);
      expect(shell.calls, isEmpty);
    });
  });
}
