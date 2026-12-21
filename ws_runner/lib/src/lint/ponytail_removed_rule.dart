import 'package:ws_runner/src/lint/change_rule.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

const String _marker = 'ponytail:';
const String _message =
    'a ponytail: limitation was removed but the code it marks stays; keep it, '
    "remove the code, or list it under the step's removes.ponytails";

/// Flags a removed `ponytail:` limitation whose code is still there.
class PonytailRemovedRule extends ChangeRule {
  @override
  String get id => 'smriti/ponytail-removed';

  @override
  String get guide => 'docs/guides/code_style.md#Comments';

  @override
  List<String> get covers => const <String>[
    'smriti/ponytail-removed',
    'ponytail: limitation was removed',
  ];

  @override
  List<LintViolation> check(ChangeSet change) {
    final Set<String> addedTexts = <String>{
      for (final FileChange file in change.files)
        for (final ChangedLine line in file.added)
          if (line.text.contains(_marker)) line.text.trim(),
    };
    final List<String> allowed = change.step?.ponytails ?? const <String>[];
    return <LintViolation>[
      for (final FileChange file in change.files)
        if (file.path.endsWith('.dart') && !file.deleted)
          for (final ChangedLine line in file.removed)
            if (line.text.contains(_marker) &&
                !_codeRemoved(file, line) &&
                !_reworded(file, line) &&
                !addedTexts.contains(line.text.trim()) &&
                !allowed.any(line.text.contains))
              violation(file.path, line.line, _message),
    ];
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
