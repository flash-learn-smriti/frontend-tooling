import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const String _kP = 'tool/agentctl/config.yaml';

const String _kCommitted = '''
budgets:
  run_tokens: 1000000
  phase_tokens: 1500000
  max_turns: 30
  attempts_per_rung: 2
  overruns: 2
  disputes_per_step: 3
  brief_tokens: 15000
  system_prompt: append
  agent_idle_minutes: 15
  agent_max_minutes: 45
  step_gate_minutes: 40
  workspace_gate_minutes: 45
  infra_retry_minutes: 30
  resume_within_minutes: 5
  lessons_max: 8
  stuck_after: 3
  skeptic_batch: 8
  review_max_rung: 2
''';

Object? _budgets(String yaml) => (loadYaml(yaml) as YamlMap)['budgets'];

Failure? _failure(Either<Failure, Budgets> r) =>
    r.match((Failure f) => f, (_) => null);

void main() {
  test("parseBudgets of null is the defaults and of config.yaml's budgets map "
      "is today's values (A11)", () {
    expect(parseBudgets(null), const Right<Failure, Budgets>(Budgets()));
    expect(
      parseBudgets(_budgets(_kCommitted)),
      const Right<Failure, Budgets>(
        Budgets(runTokens: 1000000, stepGateMinutes: 40),
      ),
    );
  });

  test(
    'cache_read_weight defaults to 0.1 and parses ints and doubles (F1)',
    () {
      expect(const Budgets().cacheReadWeight, 0.1);
      expect(
        parseBudgets(_budgets('budgets:\n  cache_read_weight: 0.25\n')),
        const Right<Failure, Budgets>(Budgets(cacheReadWeight: 0.25)),
      );
      expect(
        parseBudgets(_budgets('budgets:\n  cache_read_weight: 1\n')),
        const Right<Failure, Budgets>(Budgets(cacheReadWeight: 1)),
      );
      expect(
        parseBudgets(_budgets('budgets:\n  cache_read_weight: 0\n')),
        const Right<Failure, Budgets>(Budgets(cacheReadWeight: 0)),
      );
    },
  );

  test('cache_read_weight outside 0..1 or not a number fails naming the key '
      '(F1)', () {
    for (final String bad in <String>['-0.1', '1.5', 'heavy']) {
      expect(
        _failure(
          parseBudgets(_budgets('budgets:\n  cache_read_weight: $bad\n')),
        )?.message,
        'tool/agentctl/config.yaml: budgets.cache_read_weight must be a '
        'number from 0 to 1',
        reason: bad,
      );
    }
  });

  test('the committed config.yaml sets cache_read_weight to 0.1 (F1)', () {
    final Directory root = Directory.current;
    final String text = File('${root.path}/config.yaml').readAsStringSync();
    expect(
      parseBudgets((loadYaml(text) as YamlMap)['budgets'])
          .match((_) => null, (Budgets b) => b.cacheReadWeight),
      0.1,
    );
    expect(text, contains('cache_read_weight'));
  });

  test('a budgets node that is not a map fails with '
      "'tool/agentctl/config.yaml: budgets is not a map' (A11)", () {
    final Failure? failure = _failure(
      parseBudgets(_budgets('budgets: [1, 2]')),
    );
    expect(failure, const Failure.parse(_kP, 'budgets is not a map'));
    expect(failure!.message, 'tool/agentctl/config.yaml: budgets is not a map');
  });

  test('a key that is not a positive int fails naming the key word for '
      'word (A11)', () {
    for (final String bad in <String>['0', '-5', 'soon']) {
      final Failure? failure = _failure(
        parseBudgets(_budgets('budgets:\n  agent_idle_minutes: $bad\n')),
      );
      expect(
        failure?.message,
        'tool/agentctl/config.yaml: budgets.agent_idle_minutes must be a '
        'positive int',
        reason: bad,
      );
    }
  });

  test(
    'mutation_hunks_per_step of 0 is rejected as a non-positive int (S3)',
    () {
      expect(
        _failure(
          parseBudgets(_budgets('budgets:\n  mutation_hunks_per_step: 0\n')),
        )?.message,
        'tool/agentctl/config.yaml: budgets.mutation_hunks_per_step must be a '
        'positive int',
      );
    },
  );

  test('system_prompt other than append or replace fails word for word '
      '(A11)', () {
    expect(
      parseBudgets(_budgets('budgets:\n  system_prompt: replace\n')),
      const Right<Failure, Budgets>(Budgets(systemPrompt: 'replace')),
    );
    expect(
      _failure(parseBudgets(_budgets('budgets:\n  system_prompt: other\n')))
          ?.message,
      'tool/agentctl/config.yaml: budgets.system_prompt must be append or '
      'replace',
    );
  });

  test('gateTimeout picks workspace minutes for chain-gate and bench, step '
      'minutes otherwise (A11)', () {
    const Budgets b = Budgets(stepGateMinutes: 20, workspaceGateMinutes: 60);
    expect(b.gateTimeout('chain-gate'), const Duration(minutes: 60));
    expect(b.gateTimeout('bench'), const Duration(minutes: 60));
    expect(b.gateTimeout('green'), const Duration(minutes: 20));
    expect(b.gateTimeout('anything'), const Duration(minutes: 20));
  });

  test('Budgets.load reads the worktree file through the shim and returns '
      'defaults without one (A11)', () {
    final Directory dir = Directory.systemTemp.createTempSync(
      'agentctl_budgets_',
    );
    addTearDown(() => dir.deleteSync(recursive: true));
    final Workspace ws = Workspace(
      dir.path,
      const IoShell(),
      files: const IoFileStore(),
    );
    Budgets load() => ConfigRepository(ws.abs(_kP)).budgets().orThrow();
    expect(load(), const Budgets());
    ws.write(_kP, 'budgets:\n  run_tokens: 300000\n  max_turns: 20\n');
    expect(load(), const Budgets(runTokens: 300000, maxTurns: 20));
  });

  test('parseBudgets reads device_file_minutes and device_gate_minutes '
      '(A15)', () {
    final Either<Failure, Budgets> r = parseBudgets(
      _budgets(
        'budgets:\n  device_file_minutes: 11\n  device_gate_minutes: 22\n',
      ),
    );
    expect(
      r,
      const Right<Failure, Budgets>(
        Budgets(deviceFileMinutes: 11, deviceGateMinutes: 22),
      ),
    );
  });

  test('a budgets map without the device keys reads 30 and 75 (A15)', () {
    final Budgets b = parseBudgets(
      _budgets('budgets:\n  step_gate_minutes: 40\n'),
    ).orThrow();
    expect(b.deviceFileMinutes, 30);
    expect(b.deviceGateMinutes, 75);
  });

  test('config.yaml sets device_file_minutes 30 and device_gate_minutes 75 '
      '(A15)', () {
    final Budgets b = parseBudgets(
      (loadYaml(File('config.yaml').readAsStringSync()) as YamlMap)['budgets'],
    ).orThrow();
    expect(b.deviceFileMinutes, 30);
    expect(b.deviceGateMinutes, 75);
  });

  test('gateTimeout of a step gate with device is device_gate_minutes '
      '(A15)', () {
    const Budgets b = Budgets(stepGateMinutes: 40);
    expect(b.gateTimeout('green', device: true), const Duration(minutes: 75));
    expect(b.gateTimeout('red', device: true), const Duration(minutes: 75));
  });

  test('gateTimeout of a step gate without device is still step_gate_minutes '
      '(A15)', () {
    const Budgets b = Budgets(stepGateMinutes: 40);
    expect(b.gateTimeout('green'), const Duration(minutes: 40));
    expect(b.gateTimeout('green'), const Duration(minutes: 40));
  });

  test('gateTimeout of chain-gate with device is still '
      'workspace_gate_minutes (A15)', () {
    const Budgets b = Budgets();
    expect(
      b.gateTimeout('chain-gate', device: true),
      const Duration(minutes: 45),
    );
    expect(b.gateTimeout('bench', device: true), const Duration(minutes: 45));
  });

  test('config.yaml sets mutation_hunks_per_step to the Budgets default, a '
      'positive cap (S3)', () {
    final Object? node = (loadYaml(
      File('config.yaml').readAsStringSync(),
    ) as YamlMap)['budgets'];
    final Budgets b = parseBudgets(node).orThrow();
    expect(
      (node! as YamlMap)['mutation_hunks_per_step'],
      isA<int>().having((int v) => v, 'value', b.mutationHunksPerStep),
    );
    expect(
      (node as YamlMap)['mutation_hunks_per_step'],
      b.mutationHunksPerStep,
    );
    expect(b.mutationHunksPerStep, const Budgets().mutationHunksPerStep);
    expect(b.mutationHunksPerStep, greaterThan(0));
  });

  test('a custom mutation_hunks_per_step overrides the default and leaves '
      'disputes_per_step alone (S3)', () {
    final Budgets b = parseBudgets(
      _budgets('budgets:\n  mutation_hunks_per_step: 5'),
    ).orThrow();
    expect(b.mutationHunksPerStep, 5);
    expect(b.disputesPerStep, const Budgets().disputesPerStep);
    expect(const Budgets(mutationHunksPerStep: 7).mutationHunksPerStep, 7);
  });

  test(
    'disputes_per_step is 3 by default and in the committed config (E3)',
    () {
      expect(const Budgets().disputesPerStep, 3);
      final Budgets committed = parseBudgets(
        (loadYaml(File('config.yaml').readAsStringSync())
            as YamlMap)['budgets'],
      ).orThrow();
      expect(committed.disputesPerStep, 3);
    },
  );

  test('an absent mutation_hunks_per_step is the default (S3)', () {
    final Budgets b = parseBudgets(_budgets('budgets:\n  disputes_per_step: 5'))
        .orThrow();
    expect(b.mutationHunksPerStep, const Budgets().mutationHunksPerStep);
  });

  test('a non-positive mutation_hunks_per_step fails with a parse failure '
      '(S3)', () {
    expect(
      _failure(
        parseBudgets(_budgets('budgets:\n  mutation_hunks_per_step: 0')),
      ),
      const Failure.parse(
        _kP,
        'budgets.mutation_hunks_per_step must be a positive int',
      ),
    );
  });

  test('parseBudgets reads clone_min_lines and clone_packages', () {
    expect(
      parseBudgets(
        _budgets(
          'budgets:\n  clone_min_lines: 12\n  clone_packages: [packages]\n',
        ),
      ),
      const Right<Failure, Budgets>(
        Budgets(cloneMinLines: 12, clonePackages: <String>['packages']),
      ),
    );
  });

  test('a clone_min_lines of 0 is rejected as a non-positive int', () {
    expect(
      _failure(parseBudgets(_budgets('budgets:\n  clone_min_lines: 0\n')))
          ?.message,
      'tool/agentctl/config.yaml: budgets.clone_min_lines must be a positive '
      'int',
    );
  });

  test('a clone_packages that is not a list of strings is rejected', () {
    expect(
      _failure(parseBudgets(_budgets('budgets:\n  clone_packages: nope\n')))
          ?.message,
      'tool/agentctl/config.yaml: budgets.clone_packages must be a list of '
      'strings',
    );
  });

  group('auto_amend_scope', () {
    test('defaults to true', () {
      expect(const Budgets().autoAmendScope, isTrue);
      expect(parseBudgets(null).orThrow().autoAmendScope, isTrue);
      expect(
        parseBudgets(_budgets('budgets:\n  run_tokens: 5'))
            .orThrow()
            .autoAmendScope,
        isTrue,
      );
    });

    test('is read from the budgets map', () {
      expect(
        parseBudgets(_budgets('budgets:\n  auto_amend_scope: false'))
            .orThrow()
            .autoAmendScope,
        isFalse,
      );
      expect(
        parseBudgets(_budgets('budgets:\n  auto_amend_scope: true'))
            .orThrow()
            .autoAmendScope,
        isTrue,
      );
    });

    test('a non-bool value fails with a parse failure', () {
      expect(
        _failure(parseBudgets(_budgets('budgets:\n  auto_amend_scope: 3'))),
        const Failure.parse(
          _kP,
          'budgets.auto_amend_scope must be true or false',
        ),
      );
    });

    test('config.yaml turns it on', () {
      final Object? node = (loadYaml(
        File('config.yaml').readAsStringSync(),
      ) as YamlMap)['budgets'];
      expect((node! as YamlMap)['auto_amend_scope'], isTrue);
      expect(parseBudgets(node).orThrow().autoAmendScope, isTrue);
    });
  });

  group('platform gates', () {
    test('platform_gate_minutes defaults to 120 and parses', () {
      expect(const Budgets().platformGateMinutes, 120);
      expect(parseBudgets(null).orThrow().platformGateMinutes, 120);
      expect(
        parseBudgets(_budgets('budgets:\n  platform_gate_minutes: 90\n')),
        const Right<Failure, Budgets>(Budgets(platformGateMinutes: 90)),
      );
    });

    test('a non-positive platform_gate_minutes fails naming the key', () {
      expect(
        _failure(
          parseBudgets(_budgets('budgets:\n  platform_gate_minutes: 0\n')),
        )?.message,
        'tool/agentctl/config.yaml: budgets.platform_gate_minutes must be a '
        'positive int',
      );
    });

    test(
      'platform-builds, route-walk and chain-tests take platform_gate_minutes '
      'whatever the step and workspace budgets',
      () {
        const Budgets b = Budgets(
          stepGateMinutes: 20,
          workspaceGateMinutes: 60,
          platformGateMinutes: 90,
        );
        expect(b.gateTimeout('platform-builds'), const Duration(minutes: 90));
        expect(b.gateTimeout('route-walk'), const Duration(minutes: 90));
        expect(b.gateTimeout('chain-tests'), const Duration(minutes: 90));
      },
    );

    test('chain-lint is a workspace gate; remote-tests is a platform gate, '
        'since a Windows test run takes longer than the workspace budget', () {
      const Budgets b = Budgets(
        stepGateMinutes: 20,
        workspaceGateMinutes: 60,
        platformGateMinutes: 90,
      );
      expect(b.gateTimeout('chain-lint'), const Duration(minutes: 60));
      expect(b.gateTimeout('remote-tests'), const Duration(minutes: 90));
      expect(Budgets.platformGates, contains('remote-tests'));
      expect(Budgets.workspaceGates, isNot(contains('remote-tests')));
    });

    test('config.yaml sets platform_gate_minutes to 120', () {
      final Object? node = (loadYaml(
        File('config.yaml').readAsStringSync(),
      ) as YamlMap)['budgets'];
      expect(parseBudgets(node).orThrow().platformGateMinutes, 120);
      expect((node! as YamlMap)['platform_gate_minutes'], 120);
    });
  });
}
