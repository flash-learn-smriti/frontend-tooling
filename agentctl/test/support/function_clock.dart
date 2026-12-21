import 'package:agentctl/src/workspace/domain/clock.dart';

class FunctionClock implements Clock {
  FunctionClock(this._now, this._sleep);

  final DateTime Function() _now;
  final Future<void> Function(Duration) _sleep;

  @override
  DateTime now() => _now();

  @override
  Future<void> sleep(Duration duration) => _sleep(duration);
}
