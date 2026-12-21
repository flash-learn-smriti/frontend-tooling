part of 'docs_check.dart';

Future<void> _checkStalePaths(
  Workspace ws,
  GitRepositoryInterface git,
  List<String> issues,
) async {
  final List<String> tracked = (await git.listFiles(const <String>[]))
      .getOrElse((_) => const <String>[]);
  for (final String f in tracked) {
    if (_staleExempt.contains(f) || !ws.exists(f)) {
      continue;
    }
    final String text;
    try {
      text = ws.read(f);
    } on Exception {
      continue;
    }
    final List<String> lines = const LineSplitter().convert(text);
    final bool inVault = f.startsWith('$vaultRoot/');
    for (int i = 0; i < lines.length; i++) {
      if (_staleDocs.hasMatch(lines[i])) {
        issues.add(
          '$f:${i + 1}: "$_retiredDocs/" was retired; docs live under docs/',
        );
      }
      if (!inVault && _staleSpecs.hasMatch(lines[i])) {
        issues.add(
          '$f:${i + 1}: "$_retiredSpecs/" was retired; specs live under docs/specs/',
        );
      }
    }
  }
}
