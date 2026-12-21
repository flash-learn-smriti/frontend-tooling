import 'package:ws_runner/ws_runner.dart'
    show FileChange, isDoubleSwap, parseUnifiedDiff;

bool onlySwapsDoubles(String diff, String? before) {
  if (before == null) {
    return false;
  }
  final List<FileChange> files = parseUnifiedDiff(
    diff,
    baseSource: (String _) => before,
  );
  return files.length == 1 && isDoubleSwap(files.single);
}
