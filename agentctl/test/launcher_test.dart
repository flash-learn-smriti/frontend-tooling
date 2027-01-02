@TestOn('!windows')
library;

import 'dart:io';

import 'package:agentctl/src/plan/domain/spec.dart' show frontmatterFlag;
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

// lint-allow: smriti/test-mirror — agentctl_trusted.sh launcher script, no Dart counterpart
void main() {
  final String script = File('bin/agentctl_trusted.sh').readAsStringSync();
  late String launcher;
  late Directory tmp;
  late String repo;
  late String origin;
  late String state;
  late String log;
  late Map<String, String> env;

  String trusted() => p.join(state, 'agentctl', 'topic', 'trusted');
  String bin() => p.join(state, 'agentctl', 'topic', 'trusted-bin', 'agentctl');

  ProcessResult git(List<String> args, {String? cwd}) {
    final ProcessResult r = Process.runSync(
      'git',
      args,
      workingDirectory: cwd ?? repo,
      environment: env,
      includeParentEnvironment: false,
    );
    if (r.exitCode != 0) {
      throw StateError('git $args: ${r.stdout}${r.stderr}');
    }
    return r;
  }

  String gitOut(List<String> args, {String? cwd}) =>
      (git(args, cwd: cwd).stdout as String).trim();

  void write(String rel, String text, {String? cwd}) {
    File(p.join(cwd ?? repo, rel))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(text);
  }

  void commit(String message) {
    git(<String>['add', '-A']);
    git(<String>['commit', '-q', '--allow-empty', '-m', message]);
  }

  void requirements(String doc) {
    write('docs/specs/topic/requirements.md', doc);
    commit('requirements');
  }

  String flagged(String flag) => '---\nstatus: Draft\n$flag\n---\n# Topic\n';

  ProcessResult launch([
    List<String> args = const <String>['run-chain', 'topic', '01'],
  ]) => Process.runSync(
    'zsh',
    <String>[launcher, 'topic', ...args],
    workingDirectory: repo,
    environment: env,
    includeParentEnvironment: false,
  );

  List<String> calls([String? tool]) {
    final File f = File(log);
    if (!f.existsSync()) {
      return <String>[];
    }
    return <String>[
      for (final String l in f.readAsLinesSync())
        if (tool == null || l.startsWith('$tool\t')) l,
    ];
  }

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('agentctl_launcher_');
    final String root = tmp.resolveSymbolicLinksSync();
    repo = p.join(root, 'repo');
    origin = p.join(root, 'origin.git');
    state = p.join(root, 'state');
    log = p.join(root, 'stub.log');
    final String stubs = p.join(root, 'stubs');
    Directory(stubs).createSync(recursive: true);
    void stub(String name, String body) {
      final File f = File(p.join(stubs, name))
        ..writeAsStringSync('#!/usr/bin/env zsh\n$body');
      Process.runSync('chmod', <String>['+x', f.path]);
    }

    stub('flutter', r'''
printf 'flutter\t%s\t%s\n' "$PWD" "$*" >> "$STUB_LOG"
echo "Resolving dependencies..."
''');
    stub('dart', r'''
printf 'dart\t%s\t%s\n' "$PWD" "$*" >> "$STUB_LOG"
if [[ ${1:-} == compile ]]; then
  echo "Generated: compiled"
  out=; prev=
  for a in "$@"; do [[ $prev == -o ]] && out=$a; prev=$a; done
  cat > "$out" <<EOF
#!/usr/bin/env zsh
echo ran
printf 'bin\t%s\t%s\n' "\$AGENT_TRUSTED_ROOT" "\$*" >> "$STUB_LOG"
print -rn -- "\${AGENTCTL_HOME-unset}" > "$STUB_LOG.home"
EOF
  chmod +x "$out"
fi
''');
    env = <String, String>{
      'PATH': '$stubs:${Platform.environment['PATH'] ?? '/usr/bin:/bin'}',
      'HOME': root,
      'XDG_STATE_HOME': state,
      'STUB_LOG': log,
      '__NIXOS_SET_ENVIRONMENT_DONE': '1',
      'GIT_CONFIG_NOSYSTEM': '1',
      'GIT_CONFIG_GLOBAL': '/dev/null',
      'GIT_AUTHOR_NAME': 'Tester',
      'GIT_AUTHOR_EMAIL': 't@t',
      'GIT_COMMITTER_NAME': 'Tester',
      'GIT_COMMITTER_EMAIL': 't@t',
    };
    Directory(repo).createSync();
    git(<String>['init', '-q', '-b', 'dev']);
    write('tool/agentctl/bin/agentctl.dart', 'void main() {}\n');
    write('tool/agentctl/bin/agentctl_trusted.sh', script);
    launcher = p.join(repo, 'tool/agentctl/bin/agentctl_trusted.sh');
    write('docs/specs/topic/requirements.md', flagged(''));
    commit('base');
    Directory(origin).createSync();
    git(<String>['init', '-q', '--bare'], cwd: origin);
    // ponytail: receive-pack's detached `git maintenance --auto` would race the
    // teardown's delete, so `receive.autogc` is turned off.
    git(<String>['config', 'receive.autogc', 'false'], cwd: origin);
    git(<String>['remote', 'add', 'origin', origin]);
    git(<String>['push', '-q', 'origin', 'dev']);
    git(<String>['switch', '-q', '-c', 'feat-topic']);
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('the launcher execs dart run of the worktree when the committed spec '
      'has no flag (A7, A28)', () {
    git(<String>['remote', 'set-url', 'origin', p.join(tmp.path, 'nope.git')]);
    final ProcessResult r = launch();
    expect(r.exitCode, 0, reason: '${r.stderr}');
    expect(calls(), <String>[
      'dart\t$repo\trun tool/agentctl/bin/agentctl.dart run-chain topic 01',
    ]);
    expect(Directory(state).existsSync(), isFalse);
  });

  test('the launcher under the flag checks out the merge-base into trusted and execs it (A7)', () {
    final String dev = gitOut(<String>['rev-parse', 'dev']);
    requirements(flagged('self_hosting: true'));
    expect(gitOut(<String>['rev-parse', 'HEAD']), isNot(dev));
    final ProcessResult r = launch();
    expect(r.exitCode, 0, reason: '${r.stderr}');
    expect(r.stdout, 'ran\n', reason: 'only the binary writes to stdout');
    expect(gitOut(<String>['rev-parse', 'HEAD'], cwd: trusted()), dev);
    expect(
      Process.runSync(
        'git',
        <String>['symbolic-ref', '-q', 'HEAD'],
        workingDirectory: trusted(),
        environment: env,
      ).exitCode,
      isNot(0),
      reason: 'detached',
    );
    expect(gitOut(<String>['status', '--porcelain'], cwd: trusted()), isEmpty);
    expect(File('${bin()}.sha').readAsStringSync().trim(), dev);
    expect(calls(), <String>[
      'flutter\t${trusted()}\tpub get --enforce-lockfile',
      'dart\t${trusted()}\tcompile exe tool/agentctl/bin/agentctl.dart -o ${bin()}.tmp',
      'bin\t${trusted()}\trun-chain topic 01',
    ]);
  });

  test('the trusted binary is told where the worktree keeps agentctl', () {
    requirements(flagged('self_hosting: true'));
    expect(launch().exitCode, 0);
    expect(File('$log.home').readAsStringSync(), p.join(repo, 'tool/agentctl'));
  });

  test('the launcher reuses the binary when its stamp matches the '
      'merge-base and moves a dirty root', () {
    requirements(flagged('self_hosting: true'));
    expect(launch().exitCode, 0);
    File(log).deleteSync();

    write('junk/new.txt', 'x', cwd: trusted());
    write('tool/agentctl/bin/agentctl.dart', 'tampered\n', cwd: trusted());
    final ProcessResult again = launch(<String>['status', 'topic']);
    expect(again.exitCode, 0, reason: '${again.stderr}');
    expect(gitOut(<String>['status', '--porcelain'], cwd: trusted()), isEmpty);
    expect(
      File(p.join(trusted(), 'tool/agentctl/bin/agentctl.dart'))
          .readAsStringSync(),
      'void main() {}\n',
    );
    expect(calls('dart'), isEmpty, reason: 'the binary is current');
    expect(calls('bin'), <String>['bin\t${trusted()}\tstatus topic']);
    File(log).deleteSync();

    git(<String>['switch', '-q', 'dev']);
    write('tool/agentctl/bin/agentctl.dart', 'void main() { /* v2 */ }\n');
    commit('dev moves');
    git(<String>['push', '-q', 'origin', 'dev']);
    final String dev = gitOut(<String>['rev-parse', 'dev']);
    git(<String>['switch', '-q', 'feat-topic']);
    git(<String>['merge', '-q', '--no-edit', 'dev']);
    expect(launch().exitCode, 0);
    expect(gitOut(<String>['rev-parse', 'HEAD'], cwd: trusted()), dev);
    expect(File('${bin()}.sha').readAsStringSync().trim(), dev);
    expect(calls('dart'), hasLength(1), reason: 'recompiled at the new base');
  });

  test('the launcher parses the same tricky frontmatter lines as '
      'frontmatterFlag', () {
    final Map<String, String> docs = <String, String>{
      'plain true': '---\nself_hosting: true\n---\n',
      'plain false': '---\nself_hosting: false\n---\n',
      'absent': '---\nstatus: Draft\n---\n',
      'no space': '---\nself_hosting:true\n---\n',
      'trailing blanks': '---\nself_hosting: true \t \n---\n',
      'crlf': '---\r\nstatus: x\r\nself_hosting: true\r\n---\r\n# T\r\n',
      'quoted': '---\nself_hosting: "true"\n---\n',
      'comment': '---\nself_hosting: true # yes\n---\n',
      'word': '---\nself_hosting: yes\n---\n',
      'capital': '---\nself_hosting: True\n---\n',
      'indented': '---\n  self_hosting: true\n---\n',
      'prefixed key': '---\nnot_self_hosting: true\n---\n',
      'in the body': '---\nstatus: x\n---\nself_hosting: true\n',
      'no frontmatter': 'self_hosting: true\n',
      'leading blank line': '\n---\nself_hosting: true\n---\n',
      'unclosed': '---\nself_hosting: true\n',
      'first key wins (false first)':
          '---\nself_hosting: false\nself_hosting: true\n---\n',
      'first key wins (true first)':
          '---\nself_hosting: true\nself_hosting: false\n---\n',
      'closing line two is no close': '---\n---\nself_hosting: true\n---\n',
      'closing dashes with a suffix': '---\nself_hosting: true\n----\n',
      'no final newline': '---\nself_hosting: true\n---',
    };
    for (final MapEntry<String, String> e in docs.entries) {
      final bool want = frontmatterFlag(e.value, 'self_hosting') ?? false;
      requirements(e.value);
      if (File(log).existsSync()) {
        File(log).deleteSync();
      }
      final ProcessResult r = launch();
      expect(r.exitCode, 0, reason: '${e.key}: ${r.stderr}');
      expect(
        calls('flutter').isNotEmpty,
        want,
        reason:
            '${e.key}: ${want ? 'expected the trusted path' : 'expected dart run'}',
      );
      expect(
        calls('dart').any((String l) => l.contains('\trun ')),
        !want,
        reason: e.key,
      );
    }
  });

  test('the launcher exits 3 when fetching dev fails', () {
    requirements(flagged('self_hosting: true'));
    git(<String>['remote', 'set-url', 'origin', p.join(tmp.path, 'nope.git')]);
    final ProcessResult r = launch();
    expect(r.exitCode, 3);
    expect('${r.stderr}', contains('fetch'));
    expect(calls(), isEmpty);
  });
}
