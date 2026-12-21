abstract interface class Clock {
  DateTime now();
  Future<void> sleep(Duration duration);
}
