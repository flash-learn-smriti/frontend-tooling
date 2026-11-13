/// Longest-processing-time split of [packages] into [totalShards] shards.
///
/// An untimed package counts as the longest known time; ties go by name, and
/// to the lower shard index.
List<List<String>> shards(
  List<String> packages,
  Map<String, Duration> timings,
  int totalShards,
) {
  final known = packages
      .where(timings.containsKey)
      .map((n) => timings[n]!)
      .fold<Duration>(Duration.zero, (a, b) => a > b ? a : b);
  Duration cost(String n) => timings[n] ?? known;

  final ordered = [...packages]
    ..sort((a, b) {
      final c = cost(b).compareTo(cost(a));
      return c != 0 ? c : a.compareTo(b);
    });
  final result = List.generate(totalShards, (_) => <String>[]);
  final totals = List.filled(totalShards, Duration.zero);
  for (final name in ordered) {
    var best = 0;
    for (var i = 1; i < totalShards; i++) {
      if (totals[i] < totals[best]) best = i;
    }
    result[best].add(name);
    totals[best] += cost(name);
  }
  return result;
}
