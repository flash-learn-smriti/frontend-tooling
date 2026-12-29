import 'dart:async';
import 'dart:io';

import 'package:agentctl/src/workspace/domain/process_control.dart';

class Interrupted implements Exception {
  const Interrupted();

  @override
  String toString() => 'interrupted';
}

class Supervisor {
  Supervisor({required this.control});

  final ProcessControl control;
  final Set<int> _groups = <int>{};
  Future<void>? _stopped;

  bool get stopping => _stopped != null;

  void guard() {
    if (stopping) {
      throw const Interrupted();
    }
  }

  void register(int pid) {
    if (stopping) {
      unawaited(control.killGroup(pid));
      throw const Interrupted();
    }
    _groups.add(pid);
  }

  void unregister(int pid) => _groups.remove(pid);

  Future<void> stop() => _stopped ??= Future.wait(<Future<void>>[
    for (final int pid in _groups.toList()) control.killGroup(pid),
  ]);
}

const int interruptedExit = 130;

Future<int> runInterruptible({
  required Supervisor supervisor,
  required Future<int> Function() body,
  required void Function() onInterrupt,
  Iterable<Stream<ProcessSignal>>? signals,
  void Function(int code) exitProcess = exit,
}) async {
  final Iterable<Stream<ProcessSignal>> streams = signals ?? _signalStreams();
  Future<void>? stopping;
  final List<StreamSubscription<ProcessSignal>> subscriptions = _subscribe(
    streams,
    () {
      stopping ??= _stopAndExit(supervisor, onInterrupt, exitProcess);
    },
  );
  try {
    final int code = await body();
    final Future<void>? handling = stopping;
    if (handling == null) {
      return code;
    }
    await handling;
    return interruptedExit;
  } on Interrupted {
    await supervisor.stop();
    onInterrupt();
    return interruptedExit;
  } catch (_) {
    final Future<void>? handling = stopping;
    if (handling == null) {
      rethrow;
    }
    await handling;
    return interruptedExit;
  } finally {
    for (final StreamSubscription<ProcessSignal> s in subscriptions) {
      await s.cancel();
    }
  }
}

List<StreamSubscription<ProcessSignal>> _subscribe(
  Iterable<Stream<ProcessSignal>> streams,
  void Function() onSignal,
) => <StreamSubscription<ProcessSignal>>[
  for (final Stream<ProcessSignal> stream in streams)
    stream.listen((_) => onSignal()),
];

Future<void> _stopAndExit(
  Supervisor supervisor,
  void Function() onInterrupt,
  void Function(int code) exitProcess,
) async {
  await supervisor.stop();
  onInterrupt();
  exitProcess(interruptedExit);
}

List<Stream<ProcessSignal>> _signalStreams() {
  try {
    return <Stream<ProcessSignal>>[
      ProcessSignal.sigint.watch(),
      ProcessSignal.sigterm.watch(),
    ];
  } on SignalException {
    return const <Stream<ProcessSignal>>[];
  }
}
