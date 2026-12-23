import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

int gib(num n) => (n * bytesPerGiB).round();

void main() {
  late DateTime now;
  late int? free;

  MemoryGate gate() => MemoryGate(
    jobBytes: gib(2),
    reserveBytes: gib(1),
    available: () async => free,
    clock: () => now,
  );

  setUp(() {
    now = DateTime(2026);
    free = gib(7);
  });

  test('counts the first job as still ramping up', () async {
    final MemoryGate g = gate();
    expect(await g.admit(), isTrue);
    expect(await g.admit(), isTrue);
    expect(await g.admit(), isFalse);
  });

  test('stops counting a job once its ramp-up has passed', () async {
    final MemoryGate g = gate();
    expect(await g.admit(), isTrue);
    expect(await g.admit(), isTrue);
    expect(await g.admit(), isFalse);
    now = now.add(const Duration(seconds: 46));
    free = gib(3);
    expect(await g.admit(), isTrue);
  });

  test('refuses when free memory is below one job plus the reserve', () async {
    free = gib(2.5);
    expect(await gate().admit(), isFalse);
  });

  test('lets in when memory cannot be read', () async {
    free = null;
    final MemoryGate g = gate();
    expect(await g.admit(), isTrue);
    expect(await g.admit(), isTrue);
  });
}
