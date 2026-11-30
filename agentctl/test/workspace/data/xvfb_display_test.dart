import 'dart:io';

import 'package:agentctl/src/workspace/data/xvfb_display.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:test/test.dart';

import '../../support/fake_process.dart';

void main() {
  const mesa = '/usr/share/glvnd/egl_vendor.d/50_mesa.json';
  late Set<String> present;
  late List<String> calls;
  late List<String> madeDirs;
  late List<({String exe, List<String> args, Map<String, String> env})>
  launches;
  late FakeProcess process;
  late Object? makeDirError;
  late Object? launchError;
  late bool createSocket;

  XvfbDisplay display({
    Duration wait = const Duration(seconds: 10),
    Duration poll = const Duration(milliseconds: 100),
  }) => XvfbDisplay(
    launch: (exe, args, env) async {
      calls.add('launch');
      launches.add((exe: exe, args: args, env: env));
      if (launchError != null) throw launchError!;
      if (createSocket) {
        present.add('/tmp/.X11-unix/X${args.first.substring(1)}');
      }
      return process;
    },
    exists: present.contains,
    makeSocketDir: (dir) async {
      calls.add('mkdir');
      madeDirs.add(dir);
      if (makeDirError != null) throw makeDirError!;
    },
    wait: wait,
    poll: poll,
  );

  setUp(() {
    present = {};
    calls = [];
    madeDirs = [];
    launches = [];
    process = FakeProcess();
    makeDirError = null;
    launchError = null;
    createSocket = true;
  });

  test('creates /tmp/.X11-unix when it is missing, launches Xvfb on :99 and '
      'returns DISPLAY, GDK_BACKEND and NO_AT_BRIDGE once the socket exists '
      '(A6)', () async {
    final env = await display().start();

    expect(madeDirs, ['/tmp/.X11-unix']);
    expect(calls, ['mkdir', 'launch']);
    expect(launches, hasLength(1));
    expect(launches.single.exe, 'Xvfb');
    expect(launches.single.args, [
      ':99',
      '-screen',
      '0',
      '1920x1080x24',
      '-nolisten',
      'tcp',
    ]);
    expect(launches.single.env, isEmpty);
    expect(env, {'DISPLAY': ':99', 'GDK_BACKEND': 'x11', 'NO_AT_BRIDGE': '1'});
  });

  test('picks :100 and creates no socket dir when /tmp/.X11-unix/X99 already '
      'exists (A6)', () async {
    present.addAll(['/tmp/.X11-unix', '/tmp/.X11-unix/X99']);

    final env = await display().start();

    expect(madeDirs, isEmpty);
    expect(launches.single.args.first, ':100');
    expect(env, {'DISPLAY': ':100', 'GDK_BACKEND': 'x11', 'NO_AT_BRIDGE': '1'});
  });

  test("sets __EGL_VENDOR_LIBRARY_FILENAMES to Mesa's 50_mesa.json in "
      "Xvfb's env when that file exists (A6)", () async {
    present.addAll(['/tmp/.X11-unix', mesa]);

    await display().start();

    expect(launches.single.env, {'__EGL_VENDOR_LIBRARY_FILENAMES': mesa});
  });

  test('throws DisplayUnavailable naming Xvfb and mise run doctor when Xvfb '
      'cannot launch (A6)', () async {
    launchError = ProcessException('Xvfb', [], 'No such file or directory');

    final error = await display().start().then<Object?>(
      (_) => null,
      onError: (Object e) => e,
    );

    expect(error, isA<DisplayUnavailable>());
    final reason = (error! as DisplayUnavailable).reason;
    expect(reason, startsWith('Xvfb did not start ('));
    expect(reason, contains('No such file or directory'));
    expect(reason, endsWith('); run mise run doctor'));
    expect(error.toString(), 'display unavailable: $reason');
  });

  test('throws DisplayUnavailable and launches nothing when /tmp/.X11-unix '
      'cannot be created (A6)', () async {
    makeDirError = StateError('read-only');

    final error = await display().start().then<Object?>(
      (_) => null,
      onError: (Object e) => e,
    );

    expect(error, isA<DisplayUnavailable>());
    final reason = (error! as DisplayUnavailable).reason;
    expect(reason, startsWith('Xvfb did not start ('));
    expect(reason, contains('cannot create /tmp/.X11-unix: '));
    expect(reason, endsWith('); run mise run doctor'));
    expect(launches, isEmpty);
  });

  test('throws DisplayUnavailable and kills Xvfb when the socket has not '
      'appeared in time (A6)', () async {
    createSocket = false;

    final error = await display(
      wait: const Duration(milliseconds: 50),
      poll: const Duration(milliseconds: 5),
    ).start().then<Object?>((_) => null, onError: (Object e) => e);

    expect(error, isA<DisplayUnavailable>());
    final reason = (error! as DisplayUnavailable).reason;
    expect(reason, startsWith('Xvfb did not start ('));
    expect(reason, contains('no /tmp/.X11-unix/X99 after 50 ms'));
    expect(reason, endsWith('); run mise run doctor'));
    expect(process.signals, [ProcessSignal.sigkill]);
  });
}
