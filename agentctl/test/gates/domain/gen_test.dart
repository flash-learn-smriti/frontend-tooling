import 'package:agentctl/src/gates/domain/gen.dart';
import 'package:test/test.dart';

const String _pubspecWithBuildRunner = '''
name: demo
dev_dependencies:
  build_runner: ^2.4.0
''';

const String _pubspecPlain = '''
name: demo
''';

typedef _Call = ({String exe, List<String> args, String cwd});

({GenRun run, List<_Call> calls}) _fakeRunner(
  Map<String, ({int exitCode, String output})> replies,
) {
  final List<_Call> calls = <_Call>[];
  Future<({int exitCode, String output})> run(
    String exe,
    List<String> args,
    String cwd,
  ) async {
    calls.add((exe: exe, args: args, cwd: cwd));
    return replies[exe] ?? (exitCode: 0, output: '');
  }

  return (run: run, calls: calls);
}

Future<GenOutcome> _generate(
  String package, {
  required Map<String, String> files,
  required GenRun run,
}) => generatePackage(
  package,
  exists: (String path) => files.containsKey(path),
  read: (String path) => files[path] ?? '',
  run: run,
);

void main() {
  test('runs build_runner then gen-l10n in the package dir', () async {
    final ({GenRun run, List<_Call> calls}) f = _fakeRunner(
      <String, ({int exitCode, String output})>{},
    );
    final GenOutcome out = await _generate(
      'demo',
      files: <String, String>{
        'packages/demo/pubspec.yaml': _pubspecWithBuildRunner,
        'packages/demo/l10n.yaml': 'arb-dir: lib/l10n',
      },
      run: f.run,
    );

    expect(out.ok, isTrue);
    expect(out.summary, 'build_runner + gen-l10n in packages/demo: ok');
    expect(out.errors, isEmpty);
    expect(f.calls.map((_Call c) => c.exe), <String>['dart', 'flutter']);
    expect(f.calls.first.args, <String>[
      'run',
      'build_runner',
      'build',
      '--delete-conflicting-outputs',
    ]);
    expect(f.calls.last.args, <String>['gen-l10n']);
    expect(f.calls.every((_Call c) => c.cwd == 'packages/demo'), isTrue);
  });

  test(
    'a failing first generator still runs the second and ends failed',
    () async {
      final ({GenRun run, List<_Call> calls}) f = _fakeRunner(
        <String, ({int exitCode, String output})>{
          'dart': (exitCode: 1, output: 'SEVERE: codegen broke\nnoise'),
        },
      );
      final GenOutcome out = await _generate(
        'demo',
        files: <String, String>{
          'packages/demo/pubspec.yaml': _pubspecWithBuildRunner,
          'packages/demo/l10n.yaml': '',
        },
        run: f.run,
      );

      expect(out.ok, isFalse);
      expect(out.summary, 'build_runner + gen-l10n in packages/demo: failed');
      expect(out.errors, <String>['SEVERE: codegen broke']);
      expect(f.calls.map((_Call c) => c.exe), <String>['dart', 'flutter']);
    },
  );

  test('error lines are capped at thirty', () async {
    final String output = <String>[
      for (int i = 0; i < 40; i++) 'Error: failure $i',
    ].join('\n');
    final ({GenRun run, List<_Call> calls}) f = _fakeRunner(
      <String, ({int exitCode, String output})>{
        'dart': (exitCode: 1, output: output),
      },
    );
    final GenOutcome out = await _generate(
      'demo',
      files: <String, String>{
        'packages/demo/pubspec.yaml': _pubspecWithBuildRunner,
      },
      run: f.run,
    );

    expect(out.ok, isFalse);
    expect(out.errors, hasLength(30));
    expect(out.errors.first, 'Error: failure 0');
    expect(out.errors.last, 'Error: failure 29');
  });

  test('a package with nothing to generate runs nothing', () async {
    final ({GenRun run, List<_Call> calls}) f = _fakeRunner(
      <String, ({int exitCode, String output})>{},
    );
    final GenOutcome out = await _generate(
      'demo',
      files: <String, String>{'packages/demo/pubspec.yaml': _pubspecPlain},
      run: f.run,
    );

    expect(out.ok, isTrue);
    expect(out.summary, 'packages/demo has nothing to generate');
    expect(out.errors, isEmpty);
    expect(f.calls, isEmpty);
  });

  test('an unknown package is a usage error', () async {
    final ({GenRun run, List<_Call> calls}) f = _fakeRunner(
      <String, ({int exitCode, String output})>{},
    );
    await expectLater(
      _generate('nope', files: <String, String>{}, run: f.run),
      throwsA(
        isA<GenUsageError>().having(
          (GenUsageError e) => e.message,
          'message',
          'gen: no package nope',
        ),
      ),
    );
    expect(f.calls, isEmpty);
  });
}
