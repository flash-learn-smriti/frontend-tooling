import '../../agents/domain/step_brief.dart'
    show briefTokens, testWriterBriefTokens;
import '../../chain/domain/entities/budgets.dart';
import '../../core/dart_source.dart' show isGenerated;
import '../../workspace/domain/test_paths.dart'
    show flutterTestRun, isIntegrationTest, testValueOptions;
import '../../workspace/domain/workspace.dart';
import 'spec.dart';
import 'spec_text.dart' show markdownSection;

/// A step's limits: what keeps it inside one agent run's budget.
const maxCases = 6;
const maxIntegrationCases = 4;
const maxFiles = 3;
const maxDoBullets = 6;

/// Longest test file a step's `exemplar:` may name.
const maxExemplarLines = 200;

/// Whole files a `read:` entry may inline; larger ones name a `#Heading`.
const maxReadFileChars = 8000;

/// A step small enough for one Sonnet run: one package, one test
/// file, a short Do list, file-scoped verify commands, a listed set of `lib/`
/// files, and an implementer brief inside [budgets]' `briefTokens`.
List<String> sizeIssues(Workspace ws, Plan plan, Step step, Budgets budgets) {
  final out = <String>[];
  void add(String m) => out.add('${step.path}: $m');

  if (step.fields.containsKey('goal')) add('format 2 has no goals: drop goal:');
  if (step.packages.length != 1) {
    add('${step.packages.length} packages: a step changes exactly one package');
  }
  if (step.packages.contains('tool/agentctl') && !plan.selfHosting) {
    add('tool/agentctl needs self_hosting: true in requirements.md');
  }

  final tests = step.tests;
  final cases = tests.fold(0, (n, t) => n + t.cases.length);
  if (step.tdd == 'characterize') {
    if (cases > maxCases) add('$cases cases: at most $maxCases');
  } else {
    if (tests.length > 1) add('${tests.length} test files: at most one');
    if (cases > maxCases) add('$cases cases: at most $maxCases');
  }

  for (final t in tests) {
    if (isIntegrationTest(t.file) && t.cases.length > maxIntegrationCases) {
      add(
        '${t.cases.length} cases in ${t.file}: an integration_test file '
        'takes at most $maxIntegrationCases',
      );
    }
  }

  final dir = step.packages.length == 1
      ? ws.packageDir(step.packages.single)
      : null;
  final files = step.files;
  if (step.fields['files'] != null && step.fields['files'] is! List) {
    add('files must be a list');
  }
  if (files.isEmpty && step.tdd != 'characterize') {
    add('files: is empty: list the lib/ files the step creates or changes');
  }
  if (files.length > maxFiles) {
    add('${files.length} files: at most $maxFiles hand-written lib/ files');
  }
  for (final file in files) {
    if (dir == _agentctlDir) {
      if (!_isAgentctlSource(file)) {
        add('files: $file is not a hand-written non-test file under $dir');
      }
    } else if (dir != null && !file.startsWith('$dir/lib/')) {
      add("files: $file is not under the package's lib/");
    }
    if (isGenerated(file)) {
      add('files: $file is generated: list the file it is generated from');
    }
  }

  for (final command in step.verify) {
    if (_codegen.hasMatch(command)) {
      add(
        'verify "$command" runs codegen: the implementer runs '
        '`agentctl gen`, verify only checks',
      );
    }
    if (_runsWholeTree(command)) {
      add(
        'verify "$command" runs a whole package or folder: name the test '
        'files',
      );
    }
    _deviceIssues(command).forEach(add);
  }

  final doSection = markdownSection(step.body, 'Do') ?? '';
  final bullets = RegExp(r'^- ', multiLine: true).allMatches(doSection).length;
  if (bullets > maxDoBullets) {
    add('$bullets Do bullets: at most $maxDoBullets');
  }
  if (RegExp(r'^ {4,}- ', multiLine: true).hasMatch(doSection)) {
    add('Do is nested more than one level');
  }
  if (!RegExp(r"^## Don't", multiLine: true).hasMatch(step.body)) {
    add('body has no "## Don\'t" section');
  }

  for (final entry in step.read) {
    if (entry.contains('#') || !ws.exists(entry)) continue;
    final size = ws.read(entry).length;
    if (size > maxReadFileChars) {
      add(
        'read: $entry is $size characters: name the sections it needs '
        '(`$entry#Heading`)',
      );
    }
  }

  if (out.isEmpty) {
    for (final (name, tokens) in [
      ('brief', briefTokens(ws, plan, step, budgets: budgets)),
      (
        'test-writer brief',
        testWriterBriefTokens(ws, plan, step, budgets: budgets),
      ),
    ]) {
      if (tokens > budgets.briefTokens) {
        add(
          '$name is about $tokens tokens, over the ${budgets.briefTokens}-token '
          'budget: split the step or trim its read: and notes',
        );
      }
    }
  }
  return out;
}

const _agentctlDir = 'tool/agentctl';

/// A file `tool/agentctl` steps may list: anything hand-written under it that
/// is not a test or a manifest.
bool _isAgentctlSource(String file) =>
    file.startsWith('$_agentctlDir/') &&
    !file.startsWith('$_agentctlDir/test/') &&
    file != '$_agentctlDir/pubspec.yaml' &&
    file != '$_agentctlDir/analysis_options.yaml';

final _codegen = RegExp(r'\bbuild_runner\b|\bjust\s+(codegen|l10n)\b');

/// Whether [command] runs the whole agentctl suite, or `flutter test` or
/// `dart test` without naming a `.dart` file.
bool _runsWholeTree(String command) {
  if (_agentctlSuite.hasMatch(command)) return true;
  for (final runner in [_flutterTest, _dartTest]) {
    final args = runner.firstMatch(command)?[1];
    if (args != null && _namesNoTestFile(args)) return true;
  }
  return false;
}

bool _namesNoTestFile(String args) {
  final words = args.split(RegExp(r'[\s;&|]+')).where((w) => w.isNotEmpty);
  String? previous;
  var named = false;
  for (final w in words) {
    if (!w.startsWith('-') && !_valueOptions.contains(previous)) {
      if (!w.endsWith('.dart')) return true;
      named = true;
    }
    previous = w;
  }
  return !named;
}

final _cdInto = RegExp(r'\bcd\s+(\S+)');
final _flutterTest = RegExp(r'\bflutter\s+test\b(.*)');
final _dartTest = RegExp(r'\bdart\s+test\b(.*)');
final _agentctlSuite = RegExp(r'\bjust\s+agentctl-test\b');

/// The device-run problems of a `flutter test` verify [command].
List<String> _deviceIssues(String command) {
  final run = flutterTestRun(command);
  if (run == null) return const [];
  final device = run.device;
  final named = run.files;
  if (device != null && device != 'linux') {
    return [
      'verify "$command" runs on device $device: only -d linux is supported',
    ];
  }
  if (device == null) {
    return [
      for (final f in named)
        if (isIntegrationTest(f))
          'verify "$command" runs an integration_test file without -d linux',
    ];
  }
  return [
    for (final f in named)
      if (!isIntegrationTest(f))
        'verify "$command" runs $f on a device: -d linux takes '
            'integration_test files only',
  ];
}

const _valueOptions = testValueOptions;

/// Whether [command] runs `flutter test` over a package's golden tests from
/// [goldens]. Green runs before snap re-renders them, so it would compare
/// against stale images.
bool runsGoldens(String command, List<String> goldens) {
  final dir = _cdInto.firstMatch(command)?[1];
  final args = _flutterTest.firstMatch(command)?[1];
  if (dir == null || args == null) return false;
  if (!goldens.any((g) => g.startsWith('$dir/test/'))) return false;
  final words = args.split(RegExp(r'[\s;&|]+')).where((w) => w.isNotEmpty);
  final paths = <String>[];
  String? previous;
  for (final w in words) {
    final excluded = previous == '-x' || previous == '--exclude-tags';
    final tags = excluded ? w : w.replaceFirst('--exclude-tags=', '');
    if ((excluded || tags != w) && tags.split(',').contains('golden')) {
      return false;
    }
    if (!w.startsWith('-') && !_valueOptions.contains(previous) && !excluded) {
      paths.add(w);
    }
    previous = w;
  }
  return paths.isEmpty ||
      paths.any((path) => path == 'test' || path.startsWith('test/goldens'));
}
