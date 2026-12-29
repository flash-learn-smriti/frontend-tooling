import 'package:agentctl/src/plan/domain/lessons/goldens_declared_rule.dart'
    show isGoldensNoneWithReason;
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/step_size_rules.dart' show runsGoldens;

class StepArtifactRules {
  StepArtifactRules(this.step, this.packageDirs, this.out);

  final Step step;
  final List<String> packageDirs;
  final List<String> out;

  void add(String m) => out.add('${step.path}: $m');

  void check() {
    _goldensAndBench();
    _goldenRuns();
  }

  void _goldensAndBench() {
    for (final (String key, List<String> files) in <(String, List<String>)>[
      ('goldens', step.goldens),
      ('bench', step.bench),
    ]) {
      if (_isMalformedList(key, step.fields[key])) {
        add('$key must be a list of files');
      }
      for (final String file in files) {
        _artifactFile(key, file);
      }
    }
  }

  bool _isMalformedList(String key, Object? value) {
    if (value == null || value is List) {
      return false;
    }
    return !(key == 'goldens' && isGoldensNoneWithReason(value));
  }

  void _artifactFile(String key, String file) {
    final (String under, String suffix) = key == 'goldens'
        ? ('test/goldens/', '_golden_test.dart')
        : ('benchmark/', '_benchmark.dart');
    if (!file.endsWith(suffix)) {
      add('$key: $file is not *$suffix');
    }
    if (!packageDirs.any((String d) => file.startsWith('$d/$under'))) {
      add("$key: $file is not under a listed package's $under");
    }
  }

  void _goldenRuns() {
    if (step.goldens.isNotEmpty && step.tdd == 'none') {
      add('a tdd: none step cannot declare goldens');
    }
    if (step.isHuman) {
      return;
    }
    for (final String command in step.verify) {
      if (runsGoldens(command, step.goldens)) {
        add(
          'verify "$command" runs the declared goldens, which only snap '
          're-renders — add --exclude-tags golden or name test paths',
        );
      }
    }
  }
}
