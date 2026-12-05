import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:mocktail/mocktail.dart';

class FakeClock extends Fake implements Clock {
  FakeClock({DateTime? start}) : _now = start ?? DateTime.utc(2026);

  DateTime _now;
  final List<Duration> slept = <Duration>[];

  @override
  DateTime now() => _now;

  @override
  Future<void> sleep(Duration duration) async {
    slept.add(duration);
    _now = _now.add(duration);
  }

  void advance(Duration duration) => _now = _now.add(duration);
}
