import 'package:ws_runner/src/lint/change_rule.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

const String _marker = 'ponytail:';
const String _message =
    'a ponytail: limitation was removed but the code it marks stays; keep it, '
    "remove the code, or list it under the step's removes.ponytails";

/// Flags a removed `ponytail:` limitation whose code is still there.
class PonytailRemovedRule extends ChangeRule {
  const PonytailRemovedRule()
    : super(
        id: 'smriti/ponytail-removed',
        guide: 'docs/guides/code_style.md#Comments',
        covers: const <String>[
          'smriti/ponytail-removed',
          'ponytail: limitation was removed',
        ],
      );

  @override
  List<LintViolation> check(ChangeSet change) {
    final Set<String> addedTexts = _addedMarkerTexts(change);
    final List<String> allowed = change.step?.ponytails ?? const <String>[];
    return <LintViolation>[
      for (final FileChange file in change.files)
        if (_isCheckedDart(file)) ..._orphanedIn(file, addedTexts, allowed),
    ];
  }

  Set<String> _addedMarkerTexts(ChangeSet change) => <String>{
    for (final FileChange file in change.files)
      for (final ChangedLine line in file.added)
        if (line.text.contains(_marker)) line.text.trim(),
  };

  bool _isCheckedDart(FileChange file) =>
      file.path.endsWith('.dart') && !file.deleted;

  List<LintViolation> _orphanedIn(
    FileChange file,
    Set<String> addedTexts,
    List<String> allowed,
  ) => <LintViolation>[
    for (final ChangedLine line in file.removed)
      if (_isOrphaned(file, line, addedTexts, allowed))
        violation(file.path, line.line, _message),
  ];

  bool _isOrphaned(
    FileChange file,
    ChangedLine line,
    Set<String> addedTexts,
    List<String> allowed,
  ) {
    if (!line.text.contains(_marker)) {
      return false;
    }
    final bool kept =
        _codeRemoved(file, line) ||
        _reworded(file, line) ||
        addedTexts.contains(line.text.trim()) ||
        allowed.any(line.text.contains);
    return !kept;
  }

  bool _reworded(FileChange file, ChangedLine line) => file.added.any(
    (ChangedLine a) => a.hunk == line.hunk && a.text.contains(_marker),
  );

  bool _codeRemoved(FileChange file, ChangedLine line) {
    final String? source = file.baseSource;
    if (source == null) {
      return false;
    }
    final List<String> lines = source.split('\n');
    final Set<int> removed = <int>{
      for (final ChangedLine l in file.removed) l.line,
    };
    int index = line.line;
    while (index < lines.length) {
      final String text = lines[index].trim();
      if (text.isEmpty || text.startsWith('//')) {
        index++;
        continue;
      }
      return removed.contains(index + 1);
    }
    return false;
  }
}
