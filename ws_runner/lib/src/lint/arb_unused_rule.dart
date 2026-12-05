import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/lint/arb_source.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

/// `smriti/arb-unused`: Every message key of an `en` ARB is referenced from hand-written `lib/`
/// Dart.
///
/// ponytail: a key counts as used when any `lib/` Dart file of the workspace has `.key` as a member
/// access, so a same-named member of an unrelated type hides an unused key.
class ArbUnusedRule extends LintRule {
  static final RegExp _wordKey = RegExp(r'^[A-Za-z0-9_]+$');
  static final RegExp _memberRun = RegExp(r'\.([A-Za-z0-9_]+)');

  List<String> _libSources = const <String>[];
  Set<String>? _memberIndex;
  String? _joinedSources;

  Set<String> get _members => _memberIndex ??= _indexMembers();

  String get _joined => _joinedSources ??= _libSources.join('\n');

  Set<String> _indexMembers() => <String>{
    for (final String source in _libSources)
      for (final RegExpMatch match in _memberRun.allMatches(source))
        match.group(1)!,
  };

  @override
  String get id => 'smriti/arb-unused';

  @override
  String get guide => 'docs/guides/localization.md#Lint rules';

  @override
  List<String> get covers => const <String>[
    'smriti/arb-unused',
    'not referenced from any lib/',
  ];

  @override
  bool get crossFile => true;

  @override
  bool reportsOn(String path) => path.endsWith('_en.arb');

  @override
  bool appliesTo(String path) =>
      path.endsWith('_en.arb') || path.endsWith('.dart');

  @override
  void prepare(Map<String, String> sources) {
    _memberIndex = null;
    _joinedSources = null;
    _libSources = <String>[
      for (final MapEntry<String, String> entry in sources.entries)
        if (entry.key.endsWith('.dart') && entry.key.contains('/lib/'))
          entry.value,
    ];
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!path.endsWith('_en.arb')) {
      return const <LintViolation>[];
    }
    final ArbSource? arb = ArbSource.parse(source);
    if (arb == null) {
      return const <LintViolation>[];
    }
    return <LintViolation>[
      for (final String key in arb.keys)
        if (!_isUsed(key))
          violation(
            path,
            arb.lineOf(key),
            '"$key" is not referenced from any lib/ Dart file',
          ),
    ];
  }

  bool _isUsed(String key) => _wordKey.hasMatch(key)
      ? _members.contains(key)
      : RegExp('\\.${RegExp.escape(key)}\\b').hasMatch(_joined);
}
