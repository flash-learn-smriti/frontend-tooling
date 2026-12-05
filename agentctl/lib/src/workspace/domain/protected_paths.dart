const List<String> protectedPaths = <String>[
  'tool',
  '.claude',
  '.github',
  'docs',
  'justfile',
  'CLAUDE.md',
  'AGENTS.md',
  'melos.yaml',
  'analysis_options.yaml',
  'pubspec.yaml',
];

const String _selfHostedDir = 'tool/agentctl';
const String _selfHostedLocked = 'tool/agentctl/analysis_options.yaml';

bool isProtectedPath(String path, {bool selfHosting = false}) {
  if (selfHosting &&
      path.startsWith('$_selfHostedDir/') &&
      path != _selfHostedLocked) {
    return false;
  }
  return protectedPaths.any((String p) => path == p || path.startsWith('$p/'));
}
