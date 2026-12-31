final RegExp _removedTest = RegExp(
  r'^\s*//\s*removed-test:\s*(.+)\s+—\s+(.+?)\s*$',
);

bool isTestFile(String path) =>
    path.endsWith('.dart') &&
    (path.startsWith('test/') ||
        path.startsWith('integration_test/') ||
        path.contains('/test/') ||
        path.contains('/integration_test/'));

String? removedTestName(String line) {
  final RegExpMatch? match = _removedTest.firstMatch(line);
  if (match == null || match.group(2)!.trim().isEmpty) {
    return null;
  }
  final String name = match.group(1)!.trim();
  return name.isEmpty ? null : name;
}
