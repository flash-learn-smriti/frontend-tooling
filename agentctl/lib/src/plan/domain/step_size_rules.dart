import 'package:agentctl/src/agents/domain/step_brief.dart'
    show briefTokens, testWriterBriefTokens;
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/core/dart_source.dart' show isGenerated;
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart' show markdownSection;
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/test_paths.dart'
    show FlutterTestRun, flutterTestRun, isIntegrationTest, testValueOptions;
import 'package:agentctl/src/workspace/domain/workspace.dart';

const int maxCases = 6;
const int maxIntegrationCases = 4;
const int maxFiles = 3;
const int maxDoBullets = 6;

const int maxExemplarLines = 200;

const int maxReadFileChars = 8000;

List<String> sizeIssues(Workspace ws, Plan plan, Step step, Budgets budgets) {
  final _SizeRules rules = _SizeRules(ws, plan, step, budgets)..check();
  return rules.out;
}

class _SizeRules {
  _SizeRules(this.ws, this.plan, this.step, this.budgets);

  final Workspace ws;
  final Plan plan;
  final Step step;
  final Budgets budgets;
  final List<String> out = <String>[];

  void add(String m) => out.add('${step.path}: $m');

  void check() {
    _format();
    final List<TestSpec> tests = step.tests;
    _cases(tests);
    _files();
    for (final String command in step.verify) {
      _command(command);
    }
    _body();
    for (final String entry in step.read) {
      _readSize(entry);
    }
    if (out.isEmpty) {
      _briefBudgets();
    }
  }

  void _format() {
    if (step.fields.containsKey('goal')) {
      add('format 2 has no goals: drop goal:');
    }
    if (step.packages.length != 1) {
      add(
        '${step.packages.length} packages: a step changes exactly one package',
      );
    }
    if (step.packages.contains(_agentctlDir) && !plan.selfHosting) {
      add('$_agentctlDir needs self_hosting: true in requirements.md');
    }
  }

  void _cases(List<TestSpec> tests) {
    final int cases = tests.fold(0, (int n, TestSpec t) => n + t.cases.length);
    if (step.tdd != 'characterize' && tests.length > 1) {
      add('${tests.length} test files: at most one');
    }
    if (cases > maxCases) {
      add('$cases cases: at most $maxCases');
    }
    for (final TestSpec t in tests) {
      _integrationCases(t);
    }
  }

  void _integrationCases(TestSpec t) {
    if (isIntegrationTest(t.file) && t.cases.length > maxIntegrationCases) {
      add(
        '${t.cases.length} cases in ${t.file}: an integration_test file '
        'takes at most $maxIntegrationCases',
      );
    }
  }

  void _files() {
    final String? dir = step.packages.length == 1
        ? ws.packageDir(step.packages.single)
        : null;
    final List<String> files = step.files;
    if (step.fields['files'] != null && step.fields['files'] is! List) {
      add('files must be a list');
    }
    if (files.isEmpty && step.tdd != 'characterize') {
      add('files: is empty: list the lib/ files the step creates or changes');
    }
    final int counted = files.where((String f) => f != '$dir/AGENTS.md').length;
    if (counted > maxFiles) {
      add('$counted files: at most $maxFiles hand-written lib/ files');
    }
    for (final String file in files) {
      _fileScope(dir, file);
    }
  }

  void _fileScope(String? dir, String file) {
    if (dir != null && _isExemptFile(dir, file)) {
      return;
    }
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

  void _command(String command) {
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

  void _body() {
    final String doSection = markdownSection(step.body, 'Do') ?? '';
    final int bullets = RegExp(
      '^- ',
      multiLine: true,
    ).allMatches(doSection).length;
    if (bullets > maxDoBullets) {
      add('$bullets Do bullets: at most $maxDoBullets');
    }
    if (RegExp('^ {4,}- ', multiLine: true).hasMatch(doSection)) {
      add('Do is nested more than one level');
    }
    if (!RegExp("^## Don't", multiLine: true).hasMatch(step.body)) {
      add('body has no "## Don\'t" section');
    }
  }

  void _readSize(String entry) {
    if (entry.contains('#') || !ws.exists(entry)) {
      return;
    }
    final int size = ws.read(entry).length;
    if (size > maxReadFileChars) {
      add(
        'read: $entry is $size characters: name the sections it needs '
        '(`$entry#Heading`)',
      );
    }
  }

  void _briefBudgets() {
    for (final (String name, int tokens) in <(String, int)>[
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
}

String get _agentctlDir => HostProfile.current.agentctlDir;

bool _isExemptFile(String dir, String file) =>
    file == '$dir/AGENTS.md' || file.startsWith('$dir/test/support/');

bool _isAgentctlSource(String file) =>
    file.startsWith('$_agentctlDir/') &&
    !file.startsWith('$_agentctlDir/test/') &&
    file != '$_agentctlDir/pubspec.yaml' &&
    file != '$_agentctlDir/analysis_options.yaml';

final RegExp _codegen = RegExp(r'\bbuild_runner\b|\bjust\s+(codegen|l10n)\b');

bool _runsWholeTree(String command) {
  if (_agentctlSuite.hasMatch(command)) {
    return true;
  }
  for (final RegExp runner in <RegExp>[_flutterTest, _dartTest]) {
    final String? args = runner.firstMatch(command)?[1];
    if (args != null && _namesNoTestFile(args)) {
      return true;
    }
  }
  return false;
}

bool _namesNoTestFile(String args) {
  final Iterable<String> words = args
      .split(RegExp(r'[\s;&|]+'))
      .where((String w) => w.isNotEmpty);
  String? previous;
  bool named = false;
  for (final String w in words) {
    if (!w.startsWith('-') && !_valueOptions.contains(previous)) {
      if (!w.endsWith('.dart')) {
        return true;
      }
      named = true;
    }
    previous = w;
  }
  return !named;
}

final RegExp _cdInto = RegExp(r'\bcd\s+(\S+)');
final RegExp _flutterTest = RegExp(r'\bflutter\s+test\b(.*)');
final RegExp _dartTest = RegExp(r'\bdart\s+test\b(.*)');
final RegExp _agentctlSuite = RegExp(r'\bjust\s+agentctl-test\b');

List<String> _deviceIssues(String command) {
  final FlutterTestRun? run = flutterTestRun(command);
  if (run == null) {
    return const <String>[];
  }
  final String? device = run.device;
  final List<String> named = run.files;
  if (device != null && device != 'linux') {
    return <String>[
      'verify "$command" runs on device $device: only -d linux is supported',
    ];
  }
  if (device == null) {
    return <String>[
      for (final String f in named)
        if (isIntegrationTest(f))
          'verify "$command" runs an integration_test file without -d linux',
    ];
  }
  return <String>[
    for (final String f in named)
      if (!isIntegrationTest(f))
        'verify "$command" runs $f on a device: -d linux takes integration_test files only',
  ];
}

const Set<String> _valueOptions = testValueOptions;

bool runsGoldens(String command, List<String> goldens) {
  final String? dir = _cdInto.firstMatch(command)?[1];
  final String? args = _flutterTest.firstMatch(command)?[1];
  if (dir == null || args == null) {
    return false;
  }
  if (!goldens.any((String g) => g.startsWith('$dir/test/'))) {
    return false;
  }
  final Iterable<String> words = args
      .split(RegExp(r'[\s;&|]+'))
      .where((String w) => w.isNotEmpty);
  final List<String> paths = <String>[];
  String? previous;
  for (final String w in words) {
    final bool excluded = _isExcludeOption(previous);
    if (_excludesGolden(w, excluded)) {
      return false;
    }
    if (!w.startsWith('-') && !_valueOptions.contains(previous) && !excluded) {
      paths.add(w);
    }
    previous = w;
  }
  return _touchesGoldens(paths);
}

bool _isExcludeOption(String? previous) =>
    previous == '-x' || previous == '--exclude-tags';

bool _excludesGolden(String w, bool excluded) {
  final String tags = excluded ? w : w.replaceFirst('--exclude-tags=', '');
  return (excluded || tags != w) && tags.split(',').contains('golden');
}

bool _touchesGoldens(List<String> paths) =>
    paths.isEmpty ||
    paths.any(
      (String path) => path == 'test' || path.startsWith('test/goldens'),
    );
