/// Longest-processing-time split of [packages] into [totalShards] shards.
///
/// An untimed package counts as the longest known time; ties go by name, and
/// to the lower shard index.
List<List<String>> shards(
  List<String> packages,
  Map<String, Duration> timings,
  int totalShards,
) {
  final Duration known = packages
      .where(timings.containsKey)
      .map((String n) => timings[n]!)
      .fold<Duration>(Duration.zero, (Duration a, Duration b) => a > b ? a : b);
  Duration cost(String n) => timings[n] ?? known;

  final List<String> ordered = <String>[...packages]
    ..sort((String a, String b) {
      final int c = cost(b).compareTo(cost(a));
      return c != 0 ? c : a.compareTo(b);
    });
  final List<List<String>> result = List<List<String>>.generate(
    totalShards,
    (_) => <String>[],
  );
  final List<Duration> totals = List<Duration>.filled(
    totalShards,
    Duration.zero,
  );
  for (final String name in ordered) {
    int best = 0;
    for (int i = 1; i < totalShards; i++) {
      if (totals[i] < totals[best]) {
        best = i;
      }
    }
    result[best].add(name);
    totals[best] += cost(name);
  }
  return result;
}
