import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/gate_tooling.dart';
import 'package:agentctl/src/gates/domain/sandbox_launcher.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/recording_shell.dart';

const String _kEntry = 'tool/agentctl/bin/agentctl.dart';

class _Launcher implements SandboxLauncher {
  _Launcher(this.result);

  final ProcResult result;
  final List<List<String>> commands = <List<String>>[];
  final List<Map<String, String>> envs = <Map<String, String>>[];

  @override
  Future<ProcResult> run(
    List<String> command, {
    required String cwd,
    required Map<String, String> env,
    Duration? timeout,
  }) async {
    commands.add(command);
    envs.add(env);
    return result;
  }
}

void main() {
  late Fixture f;
  late StatePaths paths;

  setUp(() async {
    f = await Fixture.create();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_tooling_state_').path,
      files: const IoFileStore(),
    )..ensure();
  });
  tearDown(() {
    f.dispose();
    Directory(paths.dir).deleteSync(recursive: true);
  });

  Workspace wsWith(Shell shell) =>
      Workspace(f.dir.path, shell, files: const IoFileStore());

  String trustedTooling() {
    final Directory d = Directory.systemTemp.createTempSync(
      'agentctl_trusted_',
    );
    addTearDown(() => d.deleteSync(recursive: true));
    void put(String rel, String text) {
      final File file = File(p.join(d.path, rel));
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(text);
    }

    put('tool/agentctl/sandbox/run.sh', 'trusted run.sh\n');
    for (final String h in trustedHooks) {
      put('tool/agentctl/hooks/$h', 'trusted $h\n');
    }
    put('tool/agentctl/config.yaml', 'trusted config.yaml\n');
    return d.path;
  }

  Future<void> commitTooling(String marker) async {
    f.write('tool/agentctl/sandbox/run.sh', '#!/usr/bin/env zsh\n# $marker\n');
    for (final String h in trustedHooks) {
      f.write('tool/agentctl/hooks/$h', '#!/usr/bin/env zsh\n# $marker $h\n');
    }
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'tooling']);
  }

  group('requireGateSandbox', () {
    test('a sandbox that runs the version probe passes, with the SDK in the '
        'environment', () async {
      final _Launcher launcher = _Launcher(const ProcResult(0, '3.0.0', ''));

      await requireGateSandbox(f.ws, 'claude', launcher);

      expect(launcher.commands.single.last, '--version');
      expect(launcher.envs.single, <String, String>{'AGENT_SDK': 'claude'});
    });

    test('a failing probe names bubblewrap and the minimum version, then '
        'the output tail', () async {
      final _Launcher launcher = _Launcher(const ProcResult(1, 'boom', ''));

      expect(
        () => requireGateSandbox(f.ws, 'claude', launcher),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            'the gate sandbox (bubblewrap) does not run on this host. It needs '
                'unprivileged user namespaces and bubblewrap 0.11 or newer '
                '(--tmp-overlay); there is no fallback to a writable SDK:\n'
                'boom',
          ),
        ),
      );
    });
  });

  group('snapshotTooling', () {
    test('without a trusted root copies run.sh and every trusted hook from '
        'HEAD into the tooling dir', () async {
      await commitTooling('head');

      await snapshotTooling(f.ws, paths);

      expect(
        Directory(paths.toolingDir)
            .listSync()
            .map((FileSystemEntity e) => p.basename(e.path))
            .toList()
          ..sort(),
        <String>[
          'post_edit.sh',
          'pre_bash.sh',
          'pre_edit.sh',
          'pre_read.sh',
          'run.sh',
          'session_start.sh',
        ],
      );
      expect(
        File(p.join(paths.toolingDir, 'session_start.sh')).readAsStringSync(),
        contains('# head session_start.sh'),
      );
    });

    test('a rerun clears files left in the tooling dir by an earlier '
        'snapshot', () async {
      await commitTooling('head');
      File(p.join(paths.toolingDir, 'stale.sh'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('old');

      await snapshotTooling(f.ws, paths);

      expect(File(p.join(paths.toolingDir, 'stale.sh')).existsSync(), isFalse);
      expect(File(paths.runSh).existsSync(), isTrue);
    });

    test('without a trusted root a file missing from HEAD is a GateError '
        'naming the path', () async {
      expect(
        () => snapshotTooling(f.ws, paths),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            startsWith('git show HEAD:tool/agentctl/sandbox/run.sh failed: '),
          ),
        ),
      );
    });

    test('with a trusted root run.sh and the hooks come from the trusted tree, '
        'and bin/config.yaml is written from it', () async {
      f.write('tool/agentctl/sandbox/run.sh', 'workspace run.sh\n');

      await snapshotTooling(
        f.ws,
        paths,
        root: TrustedRoot(trustedTooling(), 'abc', files: const IoFileStore()),
      );

      expect(File(paths.runSh).readAsStringSync(), 'trusted run.sh\n');
      expect(
        File(p.join(paths.toolingDir, 'session_start.sh')).readAsStringSync(),
        'trusted session_start.sh\n',
      );
      expect(
        File(p.join(paths.binDir, 'config.yaml')).readAsStringSync(),
        'trusted config.yaml\n',
      );
    });

    test(
      'a chmod failure on the snapshot is a GateError with the chmod stderr',
      () async {
        final RecordingShell shell = RecordingShell()
          ..on(
            (String exe, List<String> args) => exe == 'chmod',
            const ProcResult(1, '', 'denied'),
          );

        await expectLater(
          snapshotTooling(
            wsWith(shell),
            paths,
            root: TrustedRoot(
              trustedTooling(),
              'abc',
              files: const IoFileStore(),
            ),
          ),
          throwsA(
            isA<GateError>().having(
              (GateError e) => e.message,
              'message',
              'chmod of the tooling snapshot failed: denied',
            ),
          ),
        );
      },
      skip: Platform.isWindows ? 'chmod is not run on Windows' : false,
    );
  });

  group('compileAgentctl without a trusted root', () {
    void writeSources() {
      f
        ..write(_kEntry, 'void main() {}\n')
        ..write('tool/agentctl/lib/a.dart', 'int a = 1;\n');
    }

    test('compiles the entry point into the state bin and stamps it', () async {
      writeSources();
      final RecordingShell shell = RecordingShell();

      await compileAgentctl(wsWith(shell), paths);

      final (String exe, List<dynamic> args) = shell.calls.single;
      expect(exe, 'dart');
      expect(args, <String>[
        'compile',
        'exe',
        _kEntry,
        '-o',
        paths.agentctlBin,
      ]);
      expect(File('${paths.agentctlBin}.stamp').existsSync(), isTrue);
    });

    test(
      'the stamp is the FNV-1a hash of the entry point then the lib sources, '
      'in path order',
      () async {
        writeSources();

        await compileAgentctl(wsWith(RecordingShell()), paths);

        expect(
          File('${paths.agentctlBin}.stamp').readAsStringSync(),
          'd831c454',
        );
      },
    );

    test('changing a lib source changes the stamp and recompiles', () async {
      writeSources();
      await compileAgentctl(wsWith(RecordingShell()), paths);
      File(paths.agentctlBin).writeAsStringSync('binary');
      f.write('tool/agentctl/lib/a.dart', 'int a = 2;\n');
      final RecordingShell shell = RecordingShell();

      await compileAgentctl(wsWith(shell), paths);

      expect(shell.calls, hasLength(1));
      expect(File('${paths.agentctlBin}.stamp').readAsStringSync(), 'b5aff01');
    });

    test('a present binary with an empty stamp recompiles', () async {
      writeSources();
      File(paths.agentctlBin).writeAsStringSync('binary');
      File('${paths.agentctlBin}.stamp').writeAsStringSync('');
      final RecordingShell shell = RecordingShell();

      await compileAgentctl(wsWith(shell), paths);

      expect(shell.calls.single.$1, 'dart');
      expect(File('${paths.agentctlBin}.stamp').readAsStringSync(), 'd831c454');
    });

    test(
      'an unchanged source set with a present binary compiles nothing',
      () async {
        writeSources();
        final RecordingShell shell = RecordingShell();
        await compileAgentctl(wsWith(shell), paths);
        File(paths.agentctlBin).writeAsStringSync('binary');

        await compileAgentctl(wsWith(shell), paths);

        expect(shell.calls, hasLength(1));
        expect(File(paths.agentctlBin).readAsStringSync(), 'binary');
      },
    );

    test('a stale stamp recompiles and replaces the stamp', () async {
      writeSources();
      File(paths.agentctlBin).writeAsStringSync('binary');
      File('${paths.agentctlBin}.stamp').writeAsStringSync('stale');
      final RecordingShell shell = RecordingShell();

      await compileAgentctl(wsWith(shell), paths);

      expect(shell.calls, hasLength(1));
      expect(File('${paths.agentctlBin}.stamp').readAsStringSync(), 'd831c454');
    });

    test('a failed compile is a GateError with the compiler output and no '
        'stamp', () async {
      writeSources();
      final RecordingShell shell = RecordingShell()
        ..on(
          (String exe, List<String> args) => exe == 'dart',
          const ProcResult(1, 'out', 'err'),
        );

      await expectLater(
        compileAgentctl(wsWith(shell), paths),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            'dart compile exe failed:\nout\nerr',
          ),
        ),
      );
      expect(File('${paths.agentctlBin}.stamp').existsSync(), isFalse);
    });
  });

  group('compileAgentctl with a trusted root', () {
    TrustedRoot rootAt(String ref) =>
        TrustedRoot(f.dir.path, ref, files: const IoFileStore());

    test('compiles from the trusted root and stamps it with the ref', () async {
      final RecordingShell shell = RecordingShell();

      await compileAgentctl(wsWith(shell), paths, root: rootAt('abc123'));

      expect(shell.cwds.single, f.dir.path);
      expect(
        File('${paths.agentctlBin}.stamp').readAsStringSync(),
        'trusted:abc123',
      );
    });

    void writeTrustedBin(String sha) {
      Directory(p.dirname(paths.trustedBin)).createSync(recursive: true);
      File(paths.trustedBin).writeAsStringSync('trusted binary');
      File('${paths.trustedBin}.sha').writeAsStringSync(sha);
    }

    test(
      'a trusted binary with a matching sha is copied and dart never runs',
      () async {
        writeTrustedBin('abc123\n');
        final RecordingShell shell = RecordingShell();

        await compileAgentctl(wsWith(shell), paths, root: rootAt('abc123'));

        expect(shell.calls, isEmpty);
        expect(File(paths.agentctlBin).readAsStringSync(), 'trusted binary');
        expect(File('${paths.agentctlBin}.tmp').existsSync(), isFalse);
        expect(
          File('${paths.agentctlBin}.stamp').readAsStringSync(),
          'trusted:abc123',
        );
      },
    );

    test('a trusted binary whose sha does not match the ref is compiled '
        'from the trusted root', () async {
      writeTrustedBin('other\n');
      final RecordingShell shell = RecordingShell();

      await compileAgentctl(wsWith(shell), paths, root: rootAt('abc123'));

      expect(shell.calls.single.$1, 'dart');
      expect(shell.calls.single.$2, <String>[
        'compile',
        'exe',
        _kEntry,
        '-o',
        paths.agentctlBin,
      ]);
      expect(shell.cwds.single, f.dir.path);
      expect(
        File('${paths.agentctlBin}.stamp').readAsStringSync(),
        'trusted:abc123',
      );
    });

    test('the same ref is not compiled again', () async {
      final RecordingShell shell = RecordingShell();
      await compileAgentctl(wsWith(shell), paths, root: rootAt('abc123'));
      File(paths.agentctlBin).writeAsStringSync('binary');

      await compileAgentctl(wsWith(shell), paths, root: rootAt('abc123'));

      expect(shell.calls, hasLength(1));
    });

    test(
      'a failed trusted compile is a GateError with the compiler output',
      () async {
        final RecordingShell shell = RecordingShell()
          ..on(
            (String exe, List<String> args) => exe == 'dart',
            const ProcResult(2, '', 'bad'),
          );

        await expectLater(
          compileAgentctl(wsWith(shell), paths, root: rootAt('abc123')),
          throwsA(
            isA<GateError>().having(
              (GateError e) => e.message,
              'message',
              'dart compile exe failed:\n\nbad',
            ),
          ),
        );
      },
    );
  });
}
