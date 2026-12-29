import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/session.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/dart/element/type_provider.dart';
import 'package:analyzer/dart/element/type_system.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/lint/analyzer_cache.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

typedef MatcherFallbackType = (String, String, int);

typedef MatcherLookup = ({DartType type, String file, int line});

typedef MocktailDefaults = ({List<DartType> types, TypeSystem typeSystem});

const Set<String> _matcherNames = <String>{'any', 'captureAny'};

const String _mocktailRegisterUri = 'package:mocktail/src/mocktail.dart';

const String _mocktailCallbackName = '_fallbackCallback';

Future<List<MatcherFallbackType>> matcherFallbackTypes({
  required String packageRoot,
  required List<String> testFiles,
  HostFiles files = const IoHostFiles(),
}) async {
  final AnalysisContextCollection collection = analysisCollection(
    packageRoot,
    files: files,
  );
  try {
    final List<MatcherLookup> lookups = await matcherLookups(
      collection: collection,
      testFiles: testFiles,
      files: files,
    );
    return <MatcherFallbackType>[
      for (final MatcherLookup m in lookups)
        (m.type.getDisplayString(), m.file, m.line),
    ];
  } finally {
    await collection.dispose();
  }
}

/// Every non-nullable parameter type a matcher in [testFiles] fills, minus the
/// ones mocktail's built-in fallbacks already satisfy.
Future<List<MatcherLookup>> matcherLookups({
  required AnalysisContextCollection collection,
  required List<String> testFiles,
  HostFiles files = const IoHostFiles(),
}) async {
  final List<MatcherLookup> found = <MatcherLookup>[];
  for (final String file in testFiles) {
    final String absolute = analyzerPath(file);
    if (!files.file(absolute).existsSync()) {
      continue;
    }
    final AnalysisSession session = collection
        .contextFor(absolute)
        .currentSession;
    final SomeResolvedUnitResult result = await session.getResolvedUnit(
      absolute,
    );
    if (result is! ResolvedUnitResult) {
      continue;
    }
    final _MatcherCollector collector = _MatcherCollector(
      file,
      result.lineInfo,
    );
    result.unit.accept(collector);
    if (collector.found.isEmpty) {
      continue;
    }
    final MocktailDefaults defaults = await mocktailDefaults(session);
    found.addAll(<MatcherLookup>[
      for (final MatcherLookup m in collector.found)
        if (!_coveredByDefault(m.type, defaults)) m,
    ]);
  }
  return found;
}

/// The values mocktail holds before any registration, in lookup order. Their
/// static types are read from the mocktail and dart:core libraries.
Future<MocktailDefaults> mocktailDefaults(AnalysisSession session) async {
  final SomeLibraryElementResult core = await session.getLibraryByUri(
    'dart:core',
  );
  if (core is! LibraryElementResult) {
    throw StateError('dart:core is not resolvable for fallback coverage');
  }
  final LibraryElement coreLibrary = core.element;
  final TypeProvider types = coreLibrary.typeProvider;
  final DartType never = types.neverType;
  final ClassElement? dateTime = coreLibrary.getClass('DateTime');
  final SomeLibraryElementResult register = await session.getLibraryByUri(
    _mocktailRegisterUri,
  );
  return (
    types: <DartType>[
      types.boolType,
      types.intType,
      types.doubleType,
      types.stringType,
      types.listType(never),
      types.mapType(never, never),
      types.setType(never),
      if (dateTime != null) dateTime.thisType,
      if (register is LibraryElementResult)
        for (final TopLevelFunctionElement f
            in register.element.topLevelFunctions)
          if (f.name == _mocktailCallbackName) f.type,
    ],
    typeSystem: coreLibrary.typeSystem,
  );
}

bool _coveredByDefault(DartType parameter, MocktailDefaults defaults) => <bool>[
  for (final DartType value in defaults.types)
    defaults.typeSystem.isSubtypeOf(value, parameter),
].any((bool covered) => covered);

class _MatcherCollector extends RecursiveAstVisitor<void> {
  _MatcherCollector(this._file, this._lineInfo);

  final String _file;
  final LineInfo _lineInfo;
  final List<MatcherLookup> found = <MatcherLookup>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null && _matcherNames.contains(node.methodName.name)) {
      final AstNode? parent = node.parent;
      final FormalParameterElement? parameter =
          node.correspondingParameter ??
          (parent is NamedArgument ? parent.correspondingParameter : null);
      final DartType? type = parameter?.type;
      if (type != null && _isLookupType(type)) {
        found.add((
          type: type,
          file: _file,
          line: _lineInfo.getLocation(node.offset).lineNumber,
        ));
      }
    }
    super.visitMethodInvocation(node);
  }
}

bool _isLookupType(DartType type) =>
    (type is InterfaceType || type is FunctionType || type is RecordType) &&
    type.nullabilitySuffix == NullabilitySuffix.none;
