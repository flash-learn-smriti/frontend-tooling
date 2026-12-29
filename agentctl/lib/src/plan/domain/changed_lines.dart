import 'dart:convert';

int changedLines(String before, String after) {
  const LineSplitter splitter = LineSplitter();
  final List<String> a = splitter.convert(before);
  final List<String> b = splitter.convert(after);
  List<int> previous = List<int>.filled(b.length + 1, 0);
  for (final String line in a) {
    previous = _lcsRow(line, b, previous);
  }
  return a.length + b.length - 2 * previous[b.length];
}

List<int> _lcsRow(String line, List<String> b, List<int> previous) {
  final List<int> current = List<int>.filled(b.length + 1, 0);
  for (int j = 1; j <= b.length; j++) {
    if (line == b[j - 1]) {
      current[j] = previous[j - 1] + 1;
    } else {
      current[j] = previous[j] > current[j - 1] ? previous[j] : current[j - 1];
    }
  }
  return current;
}
