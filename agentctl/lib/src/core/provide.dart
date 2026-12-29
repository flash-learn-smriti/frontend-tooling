/// Looks a run-scoped service up when it is called, so a command can name it
/// in its constructor before the run scope exists.
class Provide<T> {
  const Provide(this._look);

  final T Function() _look;

  T call() => _look();
}
