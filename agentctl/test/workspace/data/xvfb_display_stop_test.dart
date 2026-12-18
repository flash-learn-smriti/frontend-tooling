import 'dart:io';

import 'package:agentctl/src/workspace/data/xvfb_display.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:test/test.dart';

import '../../support/fake_process.dart';

void main() {
  late Set<String> present;

  XvfbDisplay display(FakeProcess process, {required List<String> launches}) =>
      XvfbDisplay(
        launch: (String exe, List<String> args, Map<String, String> env) async {
          launches.add(exe);
          present.add('/tmp/.X11-unix/X${args.first.substring(1)}');
          return process;
        },
        exists: present.contains,
        makeSocketDir: (String dir) async {},
        stopGrace: const Duration(milliseconds: 20),
      );

  setUp(() => present = <String>{'/tmp/.X11-unix'});

  test(
    'stop sends SIGTERM and returns once Xvfb exits within the grace (D13)',
    () async {
      final FakeProcess process = FakeProcess();
      final XvfbDisplay d = display(process, launches: <String>[]);
      await d.start();

      await d.stop();

      expect(process.signals, <ProcessSignal>[ProcessSignal.sigterm]);
    },
  );

  test(
    'stop sends SIGKILL when Xvfb has not exited after the grace (D13)',
    () async {
      final FakeProcess process = FakeProcess(exitsOnTerm: false);
      final XvfbDisplay d = display(process, launches: <String>[]);
      await d.start();

      await d.stop();

      expect(process.signals, <ProcessSignal>[
        ProcessSignal.sigterm,
        ProcessSignal.sigkill,
      ]);
    },
  );

  test('stop before start does nothing (D13)', () async {
    final FakeProcess process = FakeProcess();
    final List<String> launches = <String>[];

    await display(process, launches: launches).stop();

    expect(launches, isEmpty);
    expect(process.signals, isEmpty);
  });

  test('the display of DeviceRuns.none throws DisplayUnavailable on start and '
      'its stop does nothing (D5)', () async {
    final VirtualDisplay d = DeviceRuns.none.display();

    await expectLater(
      d.start,
      throwsA(
        isA<DisplayUnavailable>().having(
          (DisplayUnavailable e) => e.reason,
          'reason',
          'no display in this process',
        ),
      ),
    );
    await d.stop();
  });
}
