abstract interface class VirtualDisplay {
  Future<Map<String, String>> start();

  Future<void> stop();
}

class DisplayUnavailable implements Exception {
  DisplayUnavailable(this.reason);

  final String reason;

  @override
  String toString() => 'display unavailable: $reason';
}

class DeviceRuns {
  const DeviceRuns({
    required this.display,
    this.fileTimeout = const Duration(minutes: 30),
  });

  final VirtualDisplay Function() display;
  final Duration fileTimeout;

  static const DeviceRuns none = DeviceRuns(display: noDisplay);
}

VirtualDisplay noDisplay() => _NoDisplay();

class _NoDisplay implements VirtualDisplay {
  @override
  Future<Map<String, String>> start() =>
      throw DisplayUnavailable('no display in this process');

  @override
  Future<void> stop() async {}
}
