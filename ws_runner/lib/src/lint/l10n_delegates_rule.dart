import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:yaml/yaml.dart';

const String _kDefaultClass = 'AppLocalizations';
final RegExp _outputClassLine = RegExp(r'^\s*output-class\s*:');

/// `smriti/l10n-delegates`: Every `l10n.yaml`'s output class has its delegate registered in
/// the host's app file. Off without `lint.l10n_delegates.app_file`.
///
/// ponytail: a delegate counts as registered when `<OutputClass>.delegate` appears anywhere in
/// the app source, not only inside a delegates list.
class L10nDelegatesRule extends LintRule {
  L10nDelegatesRule({this._appFile})
    : super(
        id: 'smriti/l10n-delegates',
        guide: 'docs/guides/localization.md#Lint rules',
        covers: const <String>[
          'smriti/l10n-delegates',
          'AppLocalizations.delegate',
          'delegate is not registered',
        ],
        crossFile: true,
      );

  final String? _appFile;
  String? _appSource;

  @override
  bool appliesTo(String path) => reportsOn(path) || path.endsWith('.dart');

  @override
  bool reportsOn(String path) => p.posix.basename(path) == 'l10n.yaml';

  @override
  void prepare(Map<String, String> sources) {
    _appSource = _appFile == null ? null : sources[_appFile];
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final String? app = _appSource;
    if (app == null || !reportsOn(path)) {
      return const <LintViolation>[];
    }
    final String? outputClass = _outputClass(source);
    if (outputClass == null) {
      return const <LintViolation>[];
    }
    if (RegExp('\\b${RegExp.escape(outputClass)}\\.delegate\\b')
        .hasMatch(app)) {
      return const <LintViolation>[];
    }
    final List<String> lines = source.split('\n');
    final int index = lines.indexWhere(_outputClassLine.hasMatch);
    return <LintViolation>[
      violation(
        path,
        index < 0 ? 1 : index + 1,
        '$outputClass.delegate is not registered in $_appFile',
      ),
    ];
  }

  String? _outputClass(String source) {
    final Object? yaml;
    try {
      yaml = loadYaml(source);
    } on YamlException {
      return null;
    }
    if (yaml == null) {
      return _kDefaultClass;
    }
    if (yaml is! YamlMap) {
      return null;
    }
    final Object? value = yaml['output-class'];
    return value is String ? value : _kDefaultClass;
  }
}
