import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/commands/lint_command.dart';
import 'package:ws_runner/src/lint/lib_sources.dart';
import 'package:ws_runner/src/lint/lint_engine.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

const int _defaultIterations = 5;

class _Timed extends LintRule {
  _Timed(this.inner);

  final LintRule inner;
  final Stopwatch prepareClock = Stopwatch();
  final Stopwatch checkClock = Stopwatch();
  final Stopwatch appliesClock = Stopwatch();

  @override
  String get id => inner.id;

  @override
  String get guide => inner.guide;

  @override
  List<String> get covers => inner.covers;

  @override
  bool get needsUnit => inner.needsUnit;

  @override
  bool get crossFile => inner.crossFile;

  @override
  bool reportsOn(String path) => inner.reportsOn(path);

  @override
  bool mayReport(String path, String source) => inner.mayReport(path, source);

  @override
  bool appliesTo(String path) {
    appliesClock.start();
    final bool r = inner.appliesTo(path);
    appliesClock.stop();
    return r;
  }

  @override
  void prepare(Map<String, String> sources) {
    prepareClock.start();
    inner.prepare(sources);
    prepareClock.stop();
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    checkClock.start();
    final List<LintViolation> r = inner.check(path, source, unit);
    checkClock.stop();
    return r;
  }
}

class _RuleTime {
  _RuleTime(this.id);

  final String id;
  final List<double> prepare = <double>[];
  final List<double> check = <double>[];
  final List<double> applies = <double>[];
}

double _ms(Stopwatch s) => s.elapsedMicroseconds / 1000;

double _median(List<double> v) {
  final List<double> s = <double>[...v]..sort();
  final int n = s.length;
  return n.isOdd ? s[n ~/ 2] : (s[n ~/ 2 - 1] + s[n ~/ 2]) / 2;
}

double _min(List<double> v) => v.reduce((double a, double b) => a < b ? a : b);

String _f(double v) => v.toStringAsFixed(2);

String _root() => Directory.current.path;

void _printRuleTable(Map<String, _RuleTime> times, int top) {
  final List<_RuleTime> rows = times.values.toList()
    ..sort(
      (_RuleTime a, _RuleTime b) => (_median(b.prepare) + _median(b.check))
          .compareTo(_median(a.prepare) + _median(a.check)),
    );
  stdout.writeln(
    'rule | prepare+check median ms | prepare | check | appliesTo | min total',
  );
  for (final _RuleTime r in rows.take(top)) {
    final double total = _median(r.prepare) + _median(r.check);
    final List<double> sums = <double>[
      for (int i = 0; i < r.prepare.length; i++) r.prepare[i] + r.check[i],
    ];
    stdout.writeln(
      '${r.id} | ${_f(total)} | ${_f(_median(r.prepare))} | '
      '${_f(_median(r.check))} | ${_f(_median(r.applies))} | ${_f(_min(sums))}',
    );
  }
}

void _collect(Map<String, _RuleTime> times, List<_Timed> rules) {
  for (final _Timed r in rules) {
    final _RuleTime t = times.putIfAbsent(r.id, () => _RuleTime(r.id));
    t.prepare.add(_ms(r.prepareClock));
    t.check.add(_ms(r.checkClock));
    t.applies.add(_ms(r.appliesClock));
  }
}

List<_Timed> _timedRules() => <_Timed>[
  for (final LintRule r in defaultLintRules()) _Timed(r),
];

int _iterations(List<String> args, int from) =>
    args.length > from ? int.parse(args[from]) : _defaultIterations;

void _workspace(int iterations) {
  final String root = _root();
  final List<double> read = <double>[];
  final List<double> parse = <double>[];
  final List<double> engine = <double>[];
  final List<double> ruleSum = <double>[];
  final List<double> overhead = <double>[];
  final Map<String, _RuleTime> times = <String, _RuleTime>{};
  int files = 0;
  int dartFiles = 0;
  int violations = 0;
  for (int i = 0; i <= iterations; i++) {
    final Stopwatch readClock = Stopwatch()..start();
    final Map<String, String> sources = readLintSources(root);
    readClock.stop();
    final Stopwatch parseClock = Stopwatch()..start();
    int parsed = 0;
    for (final MapEntry<String, String> e in sources.entries) {
      if (isDartSource(e.key)) {
        parseString(content: e.value, path: e.key, throwIfDiagnostics: false);
        parsed++;
      }
    }
    parseClock.stop();
    final List<_Timed> rules = _timedRules();
    final Stopwatch engineClock = Stopwatch()..start();
    final List<LintViolation> v = LintEngine(rules).run(sources);
    engineClock.stop();
    files = sources.length;
    dartFiles = parsed;
    violations = v.length;
    if (i == 0) {
      continue;
    }
    read.add(_ms(readClock));
    parse.add(_ms(parseClock));
    engine.add(_ms(engineClock));
    final double sum = rules.fold<double>(
      0,
      (double a, _Timed r) => a + _ms(r.prepareClock) + _ms(r.checkClock),
    );
    ruleSum.add(sum);
    overhead.add(_ms(engineClock) - sum);
    _collect(times, rules);
  }
  stdout
    ..writeln('mode: workspace, iterations: $iterations (+1 warmup)')
    ..writeln(
      'files: $files, dart files parsed: $dartFiles, violations: $violations',
    )
    ..writeln('read ms: median ${_f(_median(read))} min ${_f(_min(read))}')
    ..writeln(
      'parse-all ms (standalone): median ${_f(_median(parse))} min ${_f(_min(parse))}',
    )
    ..writeln(
      'engine.run ms: median ${_f(_median(engine))} min ${_f(_min(engine))}',
    )
    ..writeln('sum rule prepare+check ms: median ${_f(_median(ruleSum))}')
    ..writeln(
      'engine overhead (parse, filtering, suppress, sort) ms: median ${_f(_median(overhead))}',
    );
  _printRuleTable(times, 15);
}

Future<void> _file(String path, int iterations) async {
  final String root = _root();
  final List<double> total = <double>[];
  final List<double> realTotal = <double>[];
  final List<double> workspaceRead = <double>[];
  final List<double> engine = <double>[];
  final List<double> setup = <double>[];
  final Map<String, _RuleTime> times = <String, _RuleTime>{};
  int violations = 0;
  bool crossRead = false;
  for (int i = 0; i <= iterations; i++) {
    final Stopwatch all = Stopwatch()..start();
    final Stopwatch setupClock = Stopwatch()..start();
    final String? rel = rootRelative(root, path);
    final Map<String, String> targets = <String, String>{
      if (rel != null && isLintSource(rel)) rel: File(path).readAsStringSync(),
    };
    final List<_Timed> rules = _timedRules();
    setupClock.stop();
    final Stopwatch readClock = Stopwatch();
    bool read = false;
    final Stopwatch engineClock = Stopwatch()..start();
    final List<LintViolation> v = LintEngine(rules).run(
      targets,
      workspace: () {
        read = true;
        readClock.start();
        final Map<String, String> s = readLintSources(root);
        readClock.stop();
        return s;
      },
    );
    engineClock.stop();
    all.stop();
    violations = v.length;
    crossRead = read;
    final Stopwatch real = Stopwatch()..start();
    await runLintFiles(
      root,
      <String>[path],
      out: StringBuffer(),
      err: StringBuffer(),
    );
    real.stop();
    if (i == 0) {
      continue;
    }
    total.add(_ms(all));
    realTotal.add(_ms(real));
    workspaceRead.add(_ms(readClock));
    engine.add(_ms(engineClock));
    setup.add(_ms(setupClock));
    _collect(times, rules);
  }
  stdout
    ..writeln('mode: file $path, iterations: $iterations (+1 warmup)')
    ..writeln('violations: $violations, workspace read triggered: $crossRead')
    ..writeln(
      'runLintFiles ms (real fn): median ${_f(_median(realTotal))} min ${_f(_min(realTotal))}',
    )
    ..writeln(
      'replica total ms: median ${_f(_median(total))} min ${_f(_min(total))}',
    )
    ..writeln(
      '  setup (read target, build rules) ms: median ${_f(_median(setup))}',
    )
    ..writeln('  engine.run ms: median ${_f(_median(engine))}')
    ..writeln(
      '  of which workspace read ms: median ${_f(_median(workspaceRead))}',
    );
  _printRuleTable(times, 15);
}

int _hash(String s) {
  int h = 0x811c9dc5;
  for (final int c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0x7fffffff;
  }
  return h;
}

const List<String> _libLayers = <String>[
  'presentation/widgets/views',
  'presentation/pages/page',
  'presentation/bloc/thing_bloc',
  'presentation/cubits',
  'presentation/interactions',
  'domain/usecases',
  'domain/entities',
  'domain/repositories',
  'data/repositories',
  'data/datasources',
];

const List<String> _testLayers = <String>[
  'presentation/widgets/views',
  'presentation/bloc/thing_bloc',
  'domain/usecases',
  'data/repositories',
  'presentation/cubits',
];

final RegExp _pkgPath = RegExp(r'^packages/([^/]+)/(.*)$');

String _renamePackage(String pkg) =>
    'feature_${pkg.replaceFirst('feature_', '')}';

String _strip(String name) {
  const List<String> suffixes = <String>[
    '_view.dart',
    '_page.dart',
    '_bloc.dart',
    '_cubit.dart',
    '_test.dart',
    '_repository.dart',
  ];
  for (final String s in suffixes) {
    if (name.endsWith(s)) {
      return '${name.substring(0, name.length - s.length)}.dart';
    }
  }
  return name;
}

String _suffix(String name) => name.endsWith('.dart')
    ? '${name.substring(0, name.length - 5)}_x.dart'
    : name;

typedef _PathMap = String Function(String path);

String _moveInto(
  String path, {
  required String Function(String rel, bool test) layer,
  String Function(String name)? rename,
}) {
  final RegExpMatch? m = _pkgPath.firstMatch(path);
  if (m == null) {
    return 'apps/remap/${path.replaceAll('/', '_')}';
  }
  final String pkg = _renamePackage(m.group(1)!);
  final String rest = m.group(2)!;
  final bool isDart = path.endsWith('.dart');
  if (!isDart) {
    return 'packages/$pkg/$rest';
  }
  final int slash = rest.lastIndexOf('/');
  final String name = rest.substring(slash + 1);
  final String newName = rename == null ? name : rename(name);
  if (rest.startsWith('lib/')) {
    return 'packages/$pkg/lib/src/${layer(path, false)}/$newName';
  }
  if (rest.startsWith('test/')) {
    return 'packages/$pkg/test/${layer(path, true)}/$newName';
  }
  return 'packages/$pkg/$rest';
}

String _hashedLayer(String path, bool test) {
  final List<String> layers = test ? _testLayers : _libLayers;
  return layers[_hash(path) % layers.length];
}

Map<String, String> _remap(Map<String, String> src, _PathMap map) {
  final Map<String, String> out = <String, String>{};
  final List<String> keys = src.keys.toList()..sort();
  for (final String k in keys) {
    out[map(k)] ??= src[k]!;
  }
  return out;
}

Map<String, String> _mutateComments(Map<String, String> src) {
  final Map<String, String> out = <String, String>{};
  for (final MapEntry<String, String> e in src.entries) {
    if (!e.key.endsWith('.dart')) {
      out[e.key] = e.value;
      continue;
    }
    final List<String> lines = e.value.split('\n');
    final StringBuffer b = StringBuffer();
    for (int i = 0; i < lines.length; i++) {
      if (i % 83 == 4) {
        b.writeln('  // prose comment on line $i');
      }
      b.write(lines[i]);
      if (i < lines.length - 1) {
        b.write('\n');
      }
    }
    out[e.key] = b.toString();
  }
  return out;
}

Map<String, String> _mutateSwaps(Map<String, String> src) {
  final Map<String, String> out = <String, String>{};
  for (final MapEntry<String, String> e in src.entries) {
    if (!e.key.endsWith('.dart')) {
      out[e.key] = e.value;
      continue;
    }
    out[e.key] = e.value
        .replaceAll(
          'Theme.of(context).colorScheme.primary',
          'Color(0xFF123456)',
        )
        .replaceAll(
          'Theme.of(context).textTheme.bodyMedium',
          'TextStyle(fontSize: 14)',
        )
        .replaceAll('const SizedBox(height: ', 'SizedBox(height: 13.')
        .replaceAll('tester.pumpAndSettle', 'tester.pump')
        .replaceAll('l10n.', "Text('Hello ")
        .replaceAll('expect(', 'expect(true, ')
        .replaceAll('await Future<void>.delayed', 'await Future.delayed')
        .replaceAll('Either<', 'Eithe<')
        .replaceAll('freezed', 'freezeds')
        .replaceAll('abstract interface class', 'abstract class')
        .replaceAll('DateTime.now()', 'DateTime.now() ?? DateTime.now()')
        .replaceAll('throw ', 'throw Exception(1) ?? throw ');
  }
  return out;
}

Map<String, String> _rotateLayers(Map<String, String> src) {
  final Map<String, String> out = <String, String>{};
  final List<String> keys = src.keys.toList()..sort();
  for (final String k in keys) {
    final String ex = k.replaceAll(
      '/lib/src/',
      '/lib/src/presentation/bloc/x_bloc/',
    );
    out[ex] ??= src[k]!;
  }
  return out;
}

const String _synLib = 'packages/feature_syn/lib/src';
const String _synTest = 'packages/feature_syn/test';

Map<String, String> _synthetic() => <String, String>{
  '$_synLib/domain/usecases/syn_a.dart':
      'void f(Random r, Stream<int> s) {\n'
      '  for (int i = 0; i < r.nextInt(5); i++) {}\n'
      '  while (r.nextBool()) {}\n'
      '  final kA = Random();\n'
      '  final t = DateTime.now();\n'
      '  final x = y as Expression<int>;\n'
      '  s.handleError(log);\n'
      '}\n'
      'enum Shade { a }\n'
      'enum ColorEnum { red, blue }\n'
      'int g(ColorEnum c) => switch (c) {\n'
      '  ColorEnum.red => 1,\n'
      '  _ => 2,\n'
      '};\n'
      'class A {\n'
      '  @override\n'
      '  dynamic noSuchMethod(Invocation i) => null;\n'
      '}\n'
      'void h() {\n'
      '  try {\n'
      '    g();\n'
      '  } on Object catch (e) {\n'
      '    if (e is FooError) return;\n'
      '    rethrow;\n'
      '  }\n'
      '}\n'
      '// ignore: totally_unknown_diagnostic\n'
      'int ig() => 1;\n',
  '$_synLib/data/syn_dao.dart':
      'Stream<int> f(Stream<int> stream) => stream.handleError(log);\n'
      'final z = DateTime.timestamp();\n',
  '$_synLib/presentation/cubits/a_cubit/cubit.dart':
      'class ACubit extends Cubit<int> {\n'
      '  ACubit(this._repo, {required BRepositoryInterface b}) : super(0);\n'
      '  final ARepository _repo;\n'
      '  Future<void> load() async {\n'
      '    emit(1);\n'
      '    await f();\n'
      '    emit(2);\n'
      '  }\n'
      '}\n'
      'class XCubit extends Cubit<int> {}\n',
  '$_synLib/presentation/bloc/deck_form_bloc/bloc.dart':
      'class DeckFormBloc extends Bloc<E, S> {\n'
      '  DeckFormBloc() : super(S()) {\n'
      '    on<DeckFormCancelSubmitEvent>(_onCancel);\n'
      '    on<DeckFormTagAddEvent>((DeckFormTagAddEvent e, Emitter<S> emit) {});\n'
      '  }\n'
      '}\n',
  '$_synLib/presentation/bloc/deck_form_bloc/barrel.dart': '',
  '$_synLib/presentation/widgets/w.dart':
      "import '../bloc/deck_form_bloc/bloc.dart';\n"
      "import 'package:feature_syn/src/presentation/bloc/deck_form_bloc/states.dart';\n",
  '$_synTest/syn_a_test.dart':
      "const String id = 'a';\n"
      'final _rows = <int>[];\n'
      'Future<void> main() async {\n'
      "  test('a', () async {\n"
      '    verify(() => m.a()).called(0);\n'
      '    verify(() => m.b()).called(on ? 1 : 0);\n'
      '    verify(() => m.save(1)).called(1);\n'
      '    verify(() => m.save(1));\n'
      '    expect(r, Right(<int>[1]));\n'
      '    expect(r, (a: <int>[1], b: 2));\n'
      '    find.byType(Skeletonizer);\n'
      "    throw TimeoutException('x');\n"
      '    final SemanticsHandle h = tester.ensureSemantics();\n'
      '    addTearDown(h.dispose);\n'
      '    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;\n'
      '    await tester.pumpAndSettle();\n'
      '    final b = FooBloc(repo: r);\n'
      '    expect(a, unorderedEquals(<int>[1]));\n'
      '    for (int i = 0; i < r.nextInt(5); i++) {}\n'
      '    final kA = Random();\n'
      '    testWidgets("w", (t) async {});\n'
      '    await Future<void>.delayed(const Duration(seconds: 1));\n'
      "  }, tags: <String>['golden']);\n"
      '}\n',
  'packages/feature_syn/pubspec.yaml':
      'name: feature_syn\nversion: 1.0.0\ndependencies:\n  intl: 0.20.2\n'
      "  path: '>=1.0.0 <2.0.0'\n  yaml: any\n  design: ^1.0.0\n"
      'dev_dependencies:\n  test: 1.2.3\n',
  'packages/feature_syn/analysis_options.yaml':
      'include: package:flutter_lints/flutter.yaml\n',
  'packages/feature_syn/AGENTS.md': '# syn\n\nDeps: infra, nothing_real\n',
  'packages/feature_syn/l10n.yaml':
      'arb-dir: lib/l10n\noutput-class: SynLocalizations\n',
  'packages/feature_syn/lib/l10n/syn_en.arb':
      '{\n  "@@locale": "en",\n  "hello": "Hi {name}",\n  "only_en": "x",\n'
      '  "nodesc": "y",\n  "@hello": {"description": ""}\n}\n',
  'packages/feature_syn/lib/l10n/syn_bn.arb': '{\n  "@@locale": "bn",\n  "hello": "Hi {who}",\n  "only_bn": "Cards"\n}\n',
  'packages/feature_syn/dart_test.yaml': 'tags:\n  slow:\n    timeout: 2x\n',
  '$_synTest/syn_w_test.dart':
      'void main() {\n'
      "  testWidgets('a', (t) async {\n"
      '    final b = FooBloc(repo: r);\n'
      '    final c = BarCubit();\n'
      '  });\n'
      '}\n',
  'tool/syn/lib/t.dart': "import 'package:flutter/widgets.dart';\n",
  'tool/syn/test/a_test.dart':
      "import 'package:fuzz_support/fuzz_support.dart';\n",
  'apps/smriti/lib/app/smriti_app.dart':
      'final List<Object> d = <Object>[\n  AppLocalizations.delegate,\n];\n',
};

Map<String, String> _overlay(Map<String, String> base) => <String, String>{
  ...base,
  ..._synthetic(),
};

Map<String, Map<String, String>> _corpus(Map<String, String> real) {
  final Map<String, Map<String, String>> out = <String, Map<String, String>>{
    'real': real,
  };
  for (final String layer in _libLayers) {
    final String tag = layer.replaceAll('/', '-');
    out['move-$tag'] = _remap(
      real,
      (String p) => _moveInto(
        p,
        layer: (String rel, bool test) =>
            test ? _testLayers[_hash(rel) % _testLayers.length] : layer,
      ),
    );
  }
  out['hashed-layers'] = _remap(
    real,
    (String p) => _moveInto(p, layer: _hashedLayer),
  );
  out['hashed-stripped'] = _remap(
    real,
    (String p) => _moveInto(p, layer: _hashedLayer, rename: _strip),
  );
  out['hashed-suffixed'] = _remap(
    real,
    (String p) => _moveInto(p, layer: _hashedLayer, rename: _suffix),
  );
  out['bloc-nested'] = _rotateLayers(real);
  final Map<String, String> hashed = out['hashed-layers']!;
  out['hashed-swaps'] = _mutateSwaps(hashed);
  out['real-comments'] = _mutateComments(real);
  out['synthetic'] = _synthetic();
  out['real-synthetic'] = _overlay(real);
  out['hashed-synthetic'] = _overlay(hashed);
  return out;
}

Map<String, Object?> _entry(LintViolation v) => <String, Object?>{
  'rule': v.rule,
  'path': v.path,
  'line': v.line,
  'message': v.message,
};

int _compareEntries(Map<String, Object?> a, Map<String, Object?> b) {
  for (final String k in <String>['path', 'line', 'rule', 'message']) {
    final int c = (a[k]! as Comparable<Object>).compareTo(b[k]!);
    if (c != 0) {
      return c;
    }
  }
  return 0;
}

void _snapshot(String outPath) {
  final String root = _root();
  final Map<String, String> real = readLintSources(root);
  final Map<String, Map<String, String>> corpus = _corpus(real);
  final Map<String, List<Map<String, Object?>>> byVariant =
      <String, List<Map<String, Object?>>>{};
  final Map<String, int> perRule = <String, int>{};
  int total = 0;
  for (final MapEntry<String, Map<String, String>> v in corpus.entries) {
    final LintEngine engine = LintEngine(defaultLintRules());
    final List<Map<String, Object?>> found = <Map<String, Object?>>[
      for (final LintViolation x in engine.run(v.value)) _entry(x),
    ]..sort(_compareEntries);
    byVariant[v.key] = found;
    total += found.length;
    for (final Map<String, Object?> e in found) {
      perRule.update(e['rule']! as String, (int n) => n + 1, ifAbsent: () => 1);
    }
    stdout.writeln(
      'variant ${v.key}: ${v.value.length} files, ${found.length} violations',
    );
  }
  final List<String> ids = LintEngine(defaultLintRules()).ids..sort();
  final Map<String, int> counts = <String, int>{
    for (final String id in ids) id: perRule[id] ?? 0,
  };
  final Map<String, Object?> doc = <String, Object?>{
    'total': total,
    'perRule': counts,
    'variants': <String, Object?>{
      for (final String k in byVariant.keys.toList()..sort()) k: byVariant[k],
    },
  };
  File(outPath)
    ..createSync(recursive: true)
    ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(doc));
  stdout.writeln('total violations: $total');
  for (final MapEntry<String, int> e in counts.entries) {
    stdout.writeln('${e.key}: ${e.value}');
  }
  final List<String> zero = <String>[
    for (final MapEntry<String, int> e in counts.entries)
      if (e.value == 0) e.key,
  ];
  stdout.writeln('rules with zero violations: ${zero.join(', ')}');
}

bool _alwaysSampled(String path) =>
    path.endsWith('_en.arb') ||
    path.endsWith('_bn.arb') ||
    path.endsWith('pubspec.yaml') ||
    path.endsWith('AGENTS.md') ||
    path.endsWith('.gitkeep') ||
    path.endsWith('l10n.yaml') ||
    path.endsWith('dart_test.yaml');

void _equiv(int n) {
  final Map<String, String> sources = readLintSources(_root());
  final List<String> paths = sources.keys.toList()..sort();
  final List<String> dart = <String>[
    for (final String p in paths)
      if (isDartSource(p)) p,
  ];
  final int step = (dart.length / n).ceil().clamp(1, dart.length);
  final Set<String> sample = <String>{
    for (int i = 0; i < dart.length; i += step) dart[i],
    for (final String p in paths)
      if (_alwaysSampled(p)) p,
  };
  final Map<String, List<String>> whole = <String, List<String>>{};
  for (final LintViolation v in LintEngine(defaultLintRules()).run(sources)) {
    (whole[v.path] ??= <String>[]).add('$v');
  }
  int mismatches = 0;
  for (final String p in sample) {
    final List<String> one = <String>[
      for (final LintViolation v in LintEngine(
        defaultLintRules(),
      ).run(<String, String>{p: sources[p]!}, workspace: () => sources))
        '$v',
    ];
    final List<String> expected = whole[p] ?? const <String>[];
    if (one.length != expected.length ||
        <int>[
          for (int i = 0; i < one.length; i++)
            if (one[i] != expected[i]) i,
        ].isNotEmpty) {
      mismatches++;
      stdout.writeln('MISMATCH $p: ${one.length} vs ${expected.length}');
    }
  }
  stdout.writeln('equiv: ${sample.length} files, $mismatches mismatches');
  if (mismatches > 0) {
    exit(1);
  }
}

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln(
      'usage: lint_bench <workspace [n]|file <path> [n]|snapshot <out.json>|equiv [n]>',
    );
    exit(64);
  }
  switch (args.first) {
    case 'workspace':
      _workspace(_iterations(args, 1));
    case 'file':
      await _file(args[1], _iterations(args, 2));
    case 'snapshot':
      _snapshot(args[1]);
    case 'equiv':
      _equiv(_iterations(args, 1));
    default:
      stderr.writeln('unknown mode ${args.first}');
      exit(64);
  }
}
