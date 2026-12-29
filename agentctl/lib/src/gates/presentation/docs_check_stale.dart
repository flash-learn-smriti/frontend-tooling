part of 'docs_check.dart';

Future<void> _checkStalePaths(
  Workspace ws,
  GitRepositoryInterface git,
  List<String> issues,
) async {
  final Map<String, String> texts = await _readStaleCandidates(ws, git);
  for (final MapEntry<String, String> e in texts.entries) {
    issues.addAll(_staleIssues(e.key, e.value));
  }
}

Future<Map<String, String>> _readStaleCandidates(
  Workspace ws,
  GitRepositoryInterface git,
) async {
  final List<String> tracked = (await git.listFiles(const <String>[]))
      .getOrElse((_) => const <String>[]);
  final Map<String, String> texts = <String, String>{};
  for (final String f in tracked) {
    if (_staleExempt.contains(f) || !ws.exists(f)) {
      continue;
    }
    try {
      texts[f] = ws.read(f);
    } on Exception {
      continue;
    }
  }
  return texts;
}

List<String> _staleIssues(String f, String text) {
  final List<String> lines = const LineSplitter().convert(text);
  final bool inVault = f.startsWith('$vaultRoot/');
  return <String>[
    for (int i = 0; i < lines.length; i++) ...<String>[
      if (_staleDocs.hasMatch(lines[i]))
        '$f:${i + 1}: "$_retiredDocs/" was retired; docs live under docs/',
      if (!inVault && _staleSpecs.hasMatch(lines[i]))
        '$f:${i + 1}: "$_retiredSpecs/" was retired; specs live under docs/specs/',
    ],
  ];
}
