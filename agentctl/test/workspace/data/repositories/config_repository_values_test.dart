import 'dart:io';

import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/entities/forbid_rule.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const String _kYaml = '''
board:
  owner: Shakleen
  number: 8
  fields: {status: Status, priority: Priority, size: Size, estimate: Estimate, start: Start date, target: Target date}
  statuses: {backlog: Backlog, draft: Draft, ready: Ready, in_progress: In progress, in_review: In review, done: Done}
steps_per_day: 10
''';

ConfigRepository _repo(String root) =>
    ConfigRepository(p.join(root, 'tool/agentctl/config.yaml'));

void main() {
  late Directory dir;
  late Workspace ws;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_config_');
    ws = Workspace(dir.path, const IoShell(), files: const IoFileStore());
  });
  tearDown(() => dir.deleteSync(recursive: true));

  void writeConfig(String yaml) => ws.write('tool/agentctl/config.yaml', yaml);

  test('loads the Smriti board and steps_per_day from config.yaml', () {
    writeConfig(_kYaml);
    final AgentctlConfig config = _repo(ws.root).board().orThrow()!;
    expect(config.stepsPerDay, 10);
    expect(config.board.owner, 'Shakleen');
    expect(config.board.number, 8);
    expect(config.board.fields, <String, String>{
      'status': 'Status',
      'priority': 'Priority',
      'size': 'Size',
      'estimate': 'Estimate',
      'start': 'Start date',
      'target': 'Target date',
    });
    expect(config.board.statuses[BoardStatus.draft], 'Draft');
    expect(config.board.statuses, hasLength(BoardStatus.values.length));
  });

  test('returns null when config.yaml is missing', () {
    expect(_repo(ws.root).board().orThrow(), isNull);
  });

  test('fails naming a missing key', () {
    writeConfig(_kYaml.replaceAll('steps_per_day: 10', ''));
    expect(
      () => _repo(ws.root).board().orThrow(),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'tool/agentctl/config.yaml: missing steps_per_day',
        ),
      ),
    );

    writeConfig(_kYaml.replaceAll('draft: Draft, ', ''));
    expect(
      () => _repo(ws.root).board().orThrow(),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          contains('board.statuses.draft'),
        ),
      ),
    );
  });

  test('maps in_progress and in_review to their option names', () {
    writeConfig(_kYaml);
    final Map<BoardStatus, String> statuses = _repo(ws.root)
        .board()
        .orThrow()!
        .board
        .statuses;
    expect(statuses[BoardStatus.inProgress], 'In progress');
    expect(statuses[BoardStatus.inReview], 'In review');
  });

  group('budgets', () {
    test('default when config.yaml has no budgets block', () {
      writeConfig(_kYaml);
      final Budgets b = _repo(ws.root).budgets().orThrow();
      expect(b.runTokens, 500000);
      expect(b.maxTurns, 30);
      expect(_repo(dir.path).budgets().orThrow().overruns, 2);
    });

    test('override only the keys given', () {
      writeConfig('$_kYaml\nbudgets:\n  run_tokens: 300000\n  max_turns: 20\n');
      final Budgets b = _repo(ws.root).budgets().orThrow();
      expect(b.runTokens, 300000);
      expect(b.maxTurns, 20);
      expect(b.phaseTokens, 1500000);
    });

    test('system_prompt is append or replace', () {
      writeConfig('$_kYaml\nbudgets:\n  system_prompt: replace\n');
      expect(_repo(ws.root).budgets().orThrow().systemPrompt, 'replace');
      writeConfig('$_kYaml\nbudgets:\n  system_prompt: other\n');
      expect(
        () => _repo(ws.root).budgets().orThrow(),
        throwsA(isA<GateError>()),
      );
    });

    test('the watchdog limits default, load and pick a limit per gate', () {
      writeConfig(_kYaml);
      final Budgets d = _repo(ws.root).budgets().orThrow();
      expect(d.agentIdleMinutes, 15);
      expect(d.agentMaxMinutes, 45);
      expect(d.stepGateMinutes, 15);
      expect(d.workspaceGateMinutes, 45);
      expect(d.agentIdle, const Duration(minutes: 15));
      expect(d.agentMax, const Duration(minutes: 45));
      for (final String gate in <String>[
        'red',
        'green',
        'snap',
        'polish',
        'check',
        'quick',
        't',
      ]) {
        expect(d.gateTimeout(gate), const Duration(minutes: 15), reason: gate);
      }
      for (final String gate in <String>['chain-gate', 'bench']) {
        expect(d.gateTimeout(gate), const Duration(minutes: 45), reason: gate);
      }

      writeConfig(
        '$_kYaml\nbudgets:\n  agent_idle_minutes: 12\n  agent_max_minutes: 30\n'
        '  step_gate_minutes: 20\n  workspace_gate_minutes: 60\n',
      );
      final Budgets b = _repo(ws.root).budgets().orThrow();
      expect(b.agentIdleMinutes, 12);
      expect(b.agentMaxMinutes, 30);
      expect(b.gateTimeout('green'), const Duration(minutes: 20));
      expect(b.gateTimeout('chain-gate'), const Duration(minutes: 60));
    });

    test('the watchdog limits reject a value that is not positive', () {
      for (final String key in <String>[
        'agent_idle_minutes',
        'agent_max_minutes',
        'step_gate_minutes',
        'workspace_gate_minutes',
      ]) {
        for (final String bad in <String>['0', '-5', 'soon']) {
          writeConfig('$_kYaml\nbudgets:\n  $key: $bad\n');
          expect(
            () => _repo(ws.root).budgets().orThrow(),
            throwsA(
              isA<GateError>().having(
                (GateError e) => e.message,
                'message',
                contains(key),
              ),
            ),
            reason: '$key: $bad',
          );
        }
      }
    });

    test('disputes_per_step defaults to 2 and is configurable', () {
      writeConfig('$_kYaml\nbudgets:\n  disputes_per_step: 2\n');
      expect(_repo(ws.root).budgets().orThrow().disputesPerStep, 2);
    });

    test('disputes_per_step defaults to 3 and is configurable', () {
      expect(const Budgets().disputesPerStep, 3);
      writeConfig('$_kYaml\nbudgets:\n  disputes_per_step: 4\n');
      expect(_repo(ws.root).budgets().orThrow().disputesPerStep, 4);
      for (final String bad in <String>['0', '-1', 'many']) {
        writeConfig('$_kYaml\nbudgets:\n  disputes_per_step: $bad\n');
        expect(
          () => _repo(ws.root).budgets().orThrow(),
          throwsA(
            isA<GateError>().having(
              (GateError e) => e.message,
              'message',
              contains('disputes_per_step'),
            ),
          ),
        );
      }
    });

    test('lessons_max defaults to 8 and is configurable', () {
      expect(const Budgets().lessonsMax, 8);
      writeConfig('$_kYaml\nbudgets:\n  lessons_max: 3\n');
      expect(_repo(ws.root).budgets().orThrow().lessonsMax, 3);
      for (final String bad in <String>['0', '-1', 'many']) {
        writeConfig('$_kYaml\nbudgets:\n  lessons_max: $bad\n');
        expect(
          () => _repo(ws.root).budgets().orThrow(),
          throwsA(
            isA<GateError>().having(
              (GateError e) => e.message,
              'message',
              contains('lessons_max'),
            ),
          ),
        );
      }
    });

    test('infra_retry_minutes defaults to 30 and is configurable', () {
      expect(const Budgets().infraRetryMinutes, 30);
      expect(const Budgets().infraRetry, const Duration(minutes: 30));
      writeConfig('$_kYaml\nbudgets:\n  infra_retry_minutes: 5\n');
      expect(
        _repo(ws.root).budgets().orThrow().infraRetry,
        const Duration(minutes: 5),
      );
      for (final String bad in <String>['0', '-1', 'long']) {
        writeConfig('$_kYaml\nbudgets:\n  infra_retry_minutes: $bad\n');
        expect(
          () => _repo(ws.root).budgets().orThrow(),
          throwsA(
            isA<GateError>().having(
              (GateError e) => e.message,
              'message',
              contains('infra_retry_minutes'),
            ),
          ),
          reason: bad,
        );
      }
    });

    test('resume_within_minutes defaults to 5 and is configurable', () {
      expect(const Budgets().resumeWithinMinutes, 5);
      expect(const Budgets().resumeWithin, const Duration(minutes: 5));
      writeConfig('$_kYaml\nbudgets:\n  resume_within_minutes: 10\n');
      expect(
        _repo(ws.root).budgets().orThrow().resumeWithin,
        const Duration(minutes: 10),
      );
      for (final String bad in <String>['0', '-1', 'warm']) {
        writeConfig('$_kYaml\nbudgets:\n  resume_within_minutes: $bad\n');
        expect(
          () => _repo(ws.root).budgets().orThrow(),
          throwsA(
            isA<GateError>().having(
              (GateError e) => e.message,
              'message',
              contains('resume_within_minutes'),
            ),
          ),
          reason: bad,
        );
      }
    });

    test('reject a value that is not a positive int', () {
      writeConfig('$_kYaml\nbudgets:\n  run_tokens: lots\n');
      expect(
        () => _repo(ws.root).budgets().orThrow(),
        throwsA(isA<GateError>()),
      );
    });
  });

  group('stuck_after', () {
    test('defaults to 3 and loads a positive int', () {
      expect(const Budgets().stuckAfter, 3);
      writeConfig(_kYaml);
      expect(_repo(ws.root).budgets().orThrow().stuckAfter, 3);
      writeConfig('$_kYaml\nbudgets:\n  stuck_after: 5\n');
      expect(_repo(ws.root).budgets().orThrow().stuckAfter, 5);
      for (final String bad in <String>['0', '-1', 'x']) {
        writeConfig('$_kYaml\nbudgets:\n  stuck_after: $bad\n');
        expect(
          () => _repo(ws.root).budgets().orThrow(),
          throwsA(
            isA<GateError>().having(
              (GateError e) => e.message,
              'message',
              contains('stuck_after'),
            ),
          ),
          reason: bad,
        );
      }
    });
  });

  group('review_max_rung', () {
    test('defaults to 2 and loads a positive int', () {
      expect(const Budgets().reviewMaxRung, 2);
      writeConfig(_kYaml);
      expect(_repo(ws.root).budgets().orThrow().reviewMaxRung, 2);
      writeConfig('$_kYaml\nbudgets:\n  review_max_rung: 3\n');
      expect(_repo(ws.root).budgets().orThrow().reviewMaxRung, 3);
      for (final String bad in <String>['0', '-1', 'x']) {
        writeConfig('$_kYaml\nbudgets:\n  review_max_rung: $bad\n');
        expect(
          () => _repo(ws.root).budgets().orThrow(),
          throwsA(
            isA<GateError>().having(
              (GateError e) => e.message,
              'message',
              contains('review_max_rung'),
            ),
          ),
          reason: bad,
        );
      }
    });
  });

  group('skeptic_batch', () {
    test('defaults to 8 and loads a positive int', () {
      expect(const Budgets().skepticBatch, 8);
      writeConfig(_kYaml);
      expect(_repo(ws.root).budgets().orThrow().skepticBatch, 8);
      writeConfig('$_kYaml\nbudgets:\n  skeptic_batch: 3\n');
      expect(_repo(ws.root).budgets().orThrow().skepticBatch, 3);
      for (final String bad in <String>['0', '-1', 'x']) {
        writeConfig('$_kYaml\nbudgets:\n  skeptic_batch: $bad\n');
        expect(
          () => _repo(ws.root).budgets().orThrow(),
          throwsA(
            isA<GateError>().having(
              (GateError e) => e.message,
              'message',
              contains('skeptic_batch'),
            ),
          ),
          reason: bad,
        );
      }
    });
  });

  group('ladder', () {
    const String rungs = '''
ladder:
  - {model: sonnet, effort: low}
  - {model: sonnet, effort: medium}
  - {model: opus, effort: high}
''';

    test("defaults to today's five rungs from rung 1 to rung 5", () {
      for (final LadderConfig l in <LadderConfig>[
        const LadderConfig(),
        _repo(ws.root).ladder().orThrow(),
      ]) {
        expect(
          <String>[
            for (final Rung r in l.rungs) '${r.number} ${r.model} ${r.effort}',
          ],
          <String>[
            '1 sonnet low',
            '2 sonnet medium',
            '3 sonnet high',
            '4 opus medium',
            '5 opus high',
          ],
        );
        expect(l.startRung('test-writer'), 1);
        expect(l.maxRung('implementer'), 5);
      }
      writeConfig(_kYaml);
      expect(_repo(ws.root).ladder().orThrow().rungs, hasLength(5));
    });

    test('loads the rung list and a start and top rung per role', () {
      writeConfig(
        '$_kYaml\n$rungs'
        'roles:\n'
        '  test-writer: {start_rung: 2}\n'
        '  fixer: {max_rung: 2}\n'
        '  implementer: {start_rung: 2, max_rung: 3}\n',
      );
      final LadderConfig l = _repo(ws.root).ladder().orThrow();
      expect(l.rungs.map((Rung r) => r.number), <int>[1, 2, 3]);
      expect(l.rungs.last.model, 'opus');
      expect(l.startRung('test-writer'), 2);
      expect(l.maxRung('test-writer'), 3);
      expect(l.startRung('fixer'), 1);
      expect(l.maxRung('fixer'), 2);
      expect((l.startRung('implementer'), l.maxRung('implementer')), (2, 3));
      expect(l.startRung('lint-fixer'), 1);
    });

    test('rejects each invalid shape naming the key', () {
      const Map<String, String> bad = <String, String>{
        'ladder: x': 'ladder',
        'ladder: []': 'ladder',
        'ladder: [x]': 'ladder[0]',
        'ladder: [{model: gpt, effort: low}]': 'ladder[0].model',
        'ladder: [{model: sonnet, effort: max}]': 'ladder[0].effort',
        'ladder: [{model: sonnet}]': 'ladder[0].effort',
        'roles: x': 'roles',
        'roles: {bogus: {start_rung: 2}}': 'roles.bogus',
        'roles: {arbiter: {start_rung: 2}}': 'roles.arbiter',
        'roles: {test-writer: x}': 'roles.test-writer',
        'roles: {test-writer: {start_rung: 0}}': 'roles.test-writer.start_rung',
        'roles: {test-writer: {start_rung: two}}':
            'roles.test-writer.start_rung',
        'roles: {test-writer: {start_rung: 3, max_rung: 2}}':
            'roles.test-writer',
        'roles: {test-writer: {max_rung: 6}}': 'roles.test-writer.max_rung',
        'roles: {test-writer: {start_rung: 6}}': 'roles.test-writer.start_rung',
      };
      for (final MapEntry<String, String>(key: String yaml, value: String named)
          in bad.entries) {
        writeConfig('$_kYaml\n$yaml\n');
        expect(
          () => _repo(ws.root).ladder().orThrow(),
          throwsA(
            isA<GateError>().having(
              (GateError e) => e.message,
              'message',
              contains(named),
            ),
          ),
          reason: yaml,
        );
      }
    });

    test(
      'the prober is pinned to rung 1 by start_rung and max_rung (#904)',
      () {
        writeConfig(
          '$_kYaml\nroles:\n  prober: {start_rung: 1, max_rung: 1}\n',
        );
        final LadderConfig l = _repo(ws.root).ladder().orThrow();
        expect(l.startRung('prober'), 1);
        expect(l.maxRung('prober'), 1);
      },
    );

    test('a role may not start or end beyond the configured rung list', () {
      writeConfig('$_kYaml\n${rungs}roles: {fixer: {max_rung: 4}}\n');
      expect(
        () => _repo(ws.root).ladder().orThrow(),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            contains('roles.fixer.max_rung'),
          ),
        ),
      );
    });
  });

  group('forbid_global', () {
    test('is empty when config.yaml is absent or has no list', () {
      expect(_repo(dir.path).forbidGlobal().orThrow(), isEmpty);
      writeConfig(_kYaml);
      expect(_repo(dir.path).forbidGlobal().orThrow(), isEmpty);
      writeConfig('$_kYaml\nforbid_global: []\n');
      expect(_repo(dir.path).forbidGlobal().orThrow(), isEmpty);
    });

    test('loads pattern and why', () {
      writeConfig(
        '$_kYaml\nforbid_global:\n  - {pattern: "any\\\\(", why: "no mocktail any"}\n',
      );
      final List<ForbidRule> rules = _repo(dir.path).forbidGlobal().orThrow();
      expect(rules, hasLength(1));
      expect(rules.single.pattern, r'any\(');
      expect(rules.single.why, 'no mocktail any');
      expect(rules.single.regExp.hasMatch('x any(y'), isTrue);
    });

    test('rejects what is not a list of {pattern, why} with a regex', () {
      for (final String bad in <String>[
        'forbid_global: x',
        'forbid_global: [x]',
        'forbid_global: [{pattern: a}]',
        'forbid_global: [{why: a}]',
        'forbid_global: [{pattern: "(unclosed", why: a}]',
      ]) {
        writeConfig('$_kYaml\n$bad\n');
        expect(
          () => _repo(dir.path).forbidGlobal().orThrow(),
          throwsA(
            isA<GateError>().having(
              (GateError e) => e.message,
              'message',
              contains('forbid_global'),
            ),
          ),
          reason: bad,
        );
      }
    });
  });
}
