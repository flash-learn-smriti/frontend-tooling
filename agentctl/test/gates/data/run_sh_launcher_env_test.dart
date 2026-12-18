import 'dart:io';

import 'package:test/test.dart';

void main() {
  late String script;

  setUp(() => script = File('sandbox/run.sh').readAsStringSync());

  test(
    'run.sh creates /run/user/<uid> with mode 0700 on its /run tmpfs (A16)',
    () {
      expect(script, contains(r'uid=$(id -u)'));
      const String dir = r'--perms 0700 --dir "/run/user/$uid"';
      expect(script, contains(dir));
      expect(
        script.indexOf(dir),
        greaterThan(script.indexOf('--tmpfs /run\n')),
      );
    },
  );

  test(
    'run.sh sets XDG_RUNTIME_DIR to /run/user/<uid> after --clearenv (A16)',
    () {
      const String env = r'--setenv XDG_RUNTIME_DIR "/run/user/$uid"';
      expect(script, contains(env));
      expect(script.indexOf(env), greaterThan(script.indexOf('--clearenv')));
    },
  );

  test('run.sh still sets HOME and binds the worktree read-write (A16)', () {
    expect(script, contains(r'--setenv HOME "$HOME"'));
    expect(script, contains(r'--bind "$WT" "$WT"'));
  });
}
