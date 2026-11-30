/// The X display a device run needs, started on demand.
abstract interface class VirtualDisplay {
  /// Starts the display and returns the env to add to the device command.
  Future<Map<String, String>> start();

  /// Stops the display; a no-op when nothing runs.
  Future<void> stop();
}

/// Thrown by [VirtualDisplay.start] when the display cannot start.
class DisplayUnavailable implements Exception {
  DisplayUnavailable(this.reason);

  final String reason;

  @override
  String toString() => 'display unavailable: $reason';
}

/// How a workspace runs device tests.
class DeviceRuns {
  const DeviceRuns({
    required this.display,
    this.fileTimeout = const Duration(minutes: 30),
  });

  final VirtualDisplay Function() display;
  final Duration fileTimeout;

  static const none = DeviceRuns(display: noDisplay);
}

VirtualDisplay noDisplay() => _NoDisplay();

class _NoDisplay implements VirtualDisplay {
  @override
  Future<Map<String, String>> start() =>
      throw DisplayUnavailable('no display in this process');

  @override
  Future<void> stop() async {}
}
