import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/session.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/dart/element/type_system.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/lint/analyzer_cache.dart';
import 'package:ws_runner/src/lint/fallback_types.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

typedef FallbackViolation = ({
  String type,
  String file,
  int line,
  String registration,
});

typedef FallbackCoverage = ({
  List<FallbackViolation> violations,
  List<String> dead,
  Map<String, int> registeredAt,
});

typedef _Registration = ({int line, DartType type});

const String fallbackConfigPath = 'test/flutter_test_config.dart';

Future<FallbackCoverage> checkFallbackCoverage({
  required String packageRoot,
  required List<String> testFiles,
  String? cacheRoot,
  HostFiles files = const IoHostFiles(),
}) async {
  final AnalysisContextCollection collection = analysisCollection(
    packageRoot,
    cacheRoot: cacheRoot,
    files: files,
  );
  try {
    final List<MatcherLookup> matched = await matcherLookups(
      collection: collection,
      testFiles: testFiles,
      files: files,
    );
    final Map<String, _Registration> registered = await _registrations(
      collection,
      packageRoot,
      files,
    );
    final List<String> names = registered.keys.toList();
    final List<DartType> registeredTypes = <DartType>[
      for (final _Registration r in registered.values) r.type,
    ];
    final TypeSystem typeSystem = await _typeSystem(collection, packageRoot);
    final List<FallbackViolation> violations = <FallbackViolation>[
      for (final MatcherLookup m in matched)
        if (!_anySatisfies(registeredTypes, m.type, typeSystem))
          (
            type: m.type.getDisplayString(),
            file: m.file,
            line: m.line,
            registration:
                'registerFallbackValue(<${m.type.getDisplayString()} value>)',
          ),
    ];
    final List<String> dead = <String>[
      for (int i = 0; i < names.length; i++)
        if (!matched.any(
          (MatcherLookup m) =>
              _isFirstMatch(registeredTypes, i, m.type, typeSystem),
        ))
          names[i],
    ];
    return (
      violations: violations,
      dead: dead,
      registeredAt: <String, int>{
        for (final String type in dead) type: registered[type]!.line,
      },
    );
  } finally {
    await collection.dispose();
  }
}

bool _anySatisfies(
  List<DartType> registered,
  DartType parameter,
  TypeSystem typeSystem,
) => registered.any(
  (DartType value) => typeSystem.isSubtypeOf(value, parameter),
);

bool _isFirstMatch(
  List<DartType> registered,
  int index,
  DartType parameter,
  TypeSystem typeSystem,
) =>
    typeSystem.isSubtypeOf(registered[index], parameter) &&
    !_anySatisfies(registered.sublist(0, index), parameter, typeSystem);

Future<TypeSystem> _typeSystem(
  AnalysisContextCollection collection,
  String packageRoot,
) async {
  final AnalysisSession session = collection
      .contextFor(analyzerPath(packageRoot))
      .currentSession;
  return (await mocktailDefaults(session)).typeSystem;
}

Future<Map<String, _Registration>> _registrations(
  AnalysisContextCollection collection,
  String packageRoot,
  HostFiles files,
) async {
  final String config = p.join(packageRoot, fallbackConfigPath);
  if (!files.file(config).existsSync()) {
    return <String, _Registration>{};
  }
  final String absolute = analyzerPath(config);
  final AnalysisSession session = collection
      .contextFor(absolute)
      .currentSession;
  final SomeResolvedUnitResult result = await session.getResolvedUnit(absolute);
  if (result is! ResolvedUnitResult) {
    return <String, _Registration>{};
  }
  final _RegistrationCollector collector = _RegistrationCollector(
    result.lineInfo,
  );
  result.unit.accept(collector);
  return collector.types;
}

class _RegistrationCollector extends RecursiveAstVisitor<void> {
  _RegistrationCollector(this._lineInfo);

  final LineInfo _lineInfo;
  final Map<String, _Registration> types = <String, _Registration>{};

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'registerFallbackValue') {
      final DartType? type = switch (node.argumentList.arguments.firstOrNull) {
        Expression value => value.staticType,
        _ => null,
      };
      if (type != null) {
        types.putIfAbsent(
          type.getDisplayString(),
          () =>
              (line: _lineInfo.getLocation(node.offset).lineNumber, type: type),
        );
      }
    }
    super.visitMethodInvocation(node);
  }
}
