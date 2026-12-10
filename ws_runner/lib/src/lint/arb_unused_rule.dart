import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/lint/arb_source.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/word_scan.dart';

/// `smriti/arb-unused`: Every message key of an `en` ARB is referenced from hand-written `lib/`
/// Dart.
///
/// ponytail: a key counts as used when any `lib/` Dart file of the workspace has `.key` as a member
/// access, so a same-named member of an unrelated type hides an unused key.
class ArbUnusedRule extends LintRule {
  static final RegExp _wordKey = RegExp(r'^[A-Za-z0-9_]+$');

  List<String> _libSources = const <String>[];
  String? _joinedSources;

  String get _joined => _joinedSources ??= _libSources.join('\n');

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
    final Set<String> used = findMemberNames(_libSources, <String>{
      for (final String key in arb.keys)
        if (_wordKey.hasMatch(key)) key,
    });
    return <LintViolation>[
      for (final String key in arb.keys)
        if (!_isUsed(key, used))
          violation(
            path,
            arb.lineOf(key),
            '"$key" is not referenced from any lib/ Dart file',
          ),
    ];
  }

  bool _isUsed(String key, Set<String> used) => _wordKey.hasMatch(key)
      ? used.contains(key)
      : RegExp('\\.${RegExp.escape(key)}\\b').hasMatch(_joined);
}
