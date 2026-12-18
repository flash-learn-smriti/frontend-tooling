import 'dart:async';
import 'dart:io';

import 'package:test/fake.dart';

class FakeProcess extends Fake implements Process {
  FakeProcess({this.exitsOnTerm = true});

  final bool exitsOnTerm;
  final List<ProcessSignal> signals = <ProcessSignal>[];
  final Completer<int> _exit = Completer<int>();

  @override
  Stream<List<int>> get stdout => const Stream<List<int>>.empty();

  @override
  Stream<List<int>> get stderr => const Stream<List<int>>.empty();

  @override
  Future<int> get exitCode => _exit.future;

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    signals.add(signal);
    final bool done = signal == ProcessSignal.sigkill || exitsOnTerm;
    if (done && !_exit.isCompleted) {
      _exit.complete(137);
    }
    return true;
  }
}
