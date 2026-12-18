import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: Clock)
class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();

  @override
  Future<void> sleep(Duration duration) => Future<void>.delayed(duration);
}
