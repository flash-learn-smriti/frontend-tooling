import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

const List<String> _kUiSuffixes = <String>[
  '_page.dart',
  '_view.dart',
  '_widget.dart',
  '_screen.dart',
  '_dialog.dart',
  '_tile.dart',
];

const List<String> _kUiDirs = <String>[
  '/presentation/widgets/',
  '/presentation/view/',
  '/presentation/views/',
  '/presentation/pages/',
];

final RegExp _kNoneWithReason = RegExp(r'^none( — | - )\s*\S');

bool _isUiFile(String path) {
  if (HostProfile.current.uiRoots.any(path.startsWith)) {
    return true;
  }
  if (!path.contains('/lib/') || !path.contains('/presentation/')) {
    return false;
  }
  return _kUiSuffixes.any(path.endsWith) || _kUiDirs.any(path.contains);
}

bool isGoldensNoneWithReason(Object? goldens) =>
    goldens is String && _kNoneWithReason.hasMatch(goldens.trim());

List<String> goldensDeclaredIssues(Workspace ws, Step step) {
  final Object? goldens = step.fields['goldens'];
  final bool declared = switch (goldens) {
    final List<Object?> list => list.isNotEmpty,
    _ => isGoldensNoneWithReason(goldens),
  };
  if (declared) {
    return const <String>[];
  }
  return <String>[
    for (final String file in step.files)
      if (_isUiFile(file))
        '${step.path}: files: $file is UI: declare goldens:, or goldens: none — <reason>',
  ];
}
