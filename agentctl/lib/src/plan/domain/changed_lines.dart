import 'dart:convert';

int changedLines(String before, String after) {
  const LineSplitter splitter = LineSplitter();
  final List<String> a = splitter.convert(before);
  final List<String> b = splitter.convert(after);
  List<int> previous = List<int>.filled(b.length + 1, 0);
  for (final String line in a) {
    final List<int> current = List<int>.filled(b.length + 1, 0);
    for (int j = 1; j <= b.length; j++) {
      current[j] = line == b[j - 1]
          ? previous[j - 1] + 1
          : (previous[j] > current[j - 1] ? previous[j] : current[j - 1]);
    }
    previous = current;
  }
  return a.length + b.length - 2 * previous[b.length];
}
