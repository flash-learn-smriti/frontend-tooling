import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:ws_runner/src/lint/change_rule.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/removed_test_directive.dart';
import 'package:ws_runner/src/lint/source_comments.dart';

final RegExp _declaration = RegExp(
  r'''^\s*(?:testWidgets|goldenTest|blocTest|group|test)(?:<[^(]*>)?\(\s*(['"])((?:\\.|(?!\1).)*)\1''',
);

final RegExp _openCall = RegExp(
  r'^\s*(?:testWidgets|goldenTest|blocTest|group|test)(?:<[^(]*>)?\(\s*$',
);

final RegExp _literal = RegExp(r'''\s*(['"])((?:\\.|(?!\1).)*)\1''');

final RegExp _specTag = RegExp(
  r'\(\s*[A-Z]{1,3}\d+[a-z]?(?:[,\s]+[A-Z]{1,3}\d+[a-z]?)*\s*\)',
);

/// `smriti/deleted-tests`: a removed test or group must come back somewhere
/// in the change, or be listed under the step's `removes.tests`.
///
/// A spec tag such as `(A3)` is ignored when names are compared.
///
/// ponytail: only a declaration whose string-literal name starts on its call's
/// line, or on the changed line right after a call that ends at `(`, is seen;
/// adjacent literals after it are joined, on that line and on the changed lines
/// that directly follow.
class DeletedTestsRule extends ChangeRule {
  const DeletedTestsRule()
    : super(
        id: 'smriti/deleted-tests',
        guide: 'docs/guides/testing.md#Lint rules',
        covers: const <String>['smriti/deleted-tests'],
      );

  @override
  List<LintViolation> check(ChangeSet change) {
    final Set<String> kept = _keptNames(change);
    final Map<String, Set<String>> directives = change.step == null
        ? <String, Set<String>>{
            for (final FileChange file in change.files)
              if (isTestFile(file.path) && !file.deleted)
                file.path: _directives(file),
          }
        : <String, Set<String>>{};
    final Set<String> deletedFileDirectives = directives.values
        .expand((Set<String> names) => names)
        .toSet();
    return <LintViolation>[
      for (final FileChange file in change.files)
        if (isTestFile(file.path) && !_wholeFileRemoved(file, change.step))
          ..._deletedIn(
            file,
            kept,
            directives[file.path] ?? <String>{},
            deletedFileDirectives,
          ),
    ];
  }

  static Set<String> _directives(FileChange file) {
    final String? source = file.headSource;
    if (source == null ||
        !file.added.any(
          (ChangedLine line) => removedTestName(line.text) != null,
        )) {
      return <String>{};
    }
    final Set<int> added = file.added
        .map((ChangedLine line) => line.line)
        .toSet();
    return <String>{
      for (final SourceComment comment in sourceComments(
        parseString(
          content: source,
          path: file.path,
          throwIfDiagnostics: false,
        ).unit,
        source,
      ))
        if (!comment.trailing &&
            !comment.isBlock &&
            added.contains(comment.line))
          ?removedTestName(comment.text),
    };
  }

  static Set<String> _keptNames(ChangeSet change) => <String>{
    for (final String name in change.step?.tests ?? const <String>[])
      _untagged(name),
    for (final FileChange file in change.files)
      if (isTestFile(file.path))
        for (final (_, String name) in _names(file.added)) _untagged(name),
  };

  List<LintViolation> _deletedIn(
    FileChange file,
    Set<String> kept,
    Set<String> removed,
    Set<String> deletedFileDirectives,
  ) {
    return <LintViolation>[
      for (final (int line, String name) in _names(file.removed))
        if (!kept.contains(_untagged(name)) &&
            !removed.contains(name.trim()) &&
            !(file.deleted &&
                deletedFileDirectives.contains(
                  '${file.path} :: ${name.trim()}',
                )))
          violation(
            file.path,
            line,
            'test "$name" was deleted; restore it, or list it under the '
            "step's removes.tests",
          ),
    ];
  }

  static String _untagged(String name) =>
      name.replaceAll(_specTag, '').replaceAll(RegExp(r'\s+'), ' ').trim();

  static bool _wholeFileRemoved(FileChange file, StepAllowances? step) =>
      file.deleted &&
      (step?.removesFiles.contains(file.path) == true ||
          step?.removesFiles.contains(file.oldPath) == true);

  static List<(int, String)> _names(List<ChangedLine> lines) => <(int, String)>[
    for (int i = 0; i < lines.length; i++)
      if (_declaration.firstMatch(lines[i].text) case final RegExpMatch m)
        (lines[i].line, _joined(lines, i, m))
      else if (_openCall.hasMatch(lines[i].text) &&
          i + 1 < lines.length &&
          lines[i + 1].line == lines[i].line + 1)
        if (_literal.matchAsPrefix(lines[i + 1].text) case final RegExpMatch m)
          (lines[i].line, _joined(lines, i + 1, m)),
  ];

  static String _joined(List<ChangedLine> lines, int index, RegExpMatch first) {
    final StringBuffer name = StringBuffer(first.group(2)!);
    int i = index;
    int at = first.end;
    while (true) {
      if (_literal.matchAsPrefix(lines[i].text, at) case final RegExpMatch m) {
        name.write(m.group(2));
        at = m.end;
      } else if (lines[i].text.substring(at).trim().isEmpty &&
          i + 1 < lines.length &&
          lines[i + 1].line == lines[i].line + 1 &&
          _literal.matchAsPrefix(lines[i + 1].text) != null) {
        i++;
        at = 0;
      } else {
        return name.toString();
      }
    }
  }
}
