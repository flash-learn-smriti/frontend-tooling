import 'dart:convert';

/// Lines added plus lines removed between [before] and [after], by a
/// longest-common-subsequence line diff; lines split by `LineSplitter`.
int changedLines(String before, String after) {
  const splitter = LineSplitter();
  final a = splitter.convert(before);
  final b = splitter.convert(after);
  var previous = List.filled(b.length + 1, 0);
  for (final line in a) {
    final current = List.filled(b.length + 1, 0);
    for (var j = 1; j <= b.length; j++) {
      current[j] = line == b[j - 1]
          ? previous[j - 1] + 1
          : (previous[j] > current[j - 1] ? previous[j] : current[j - 1]);
    }
    previous = current;
  }
  return a.length + b.length - 2 * previous[b.length];
}
