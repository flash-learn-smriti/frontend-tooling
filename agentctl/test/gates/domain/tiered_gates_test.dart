import 'dart:async';

import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/gates/domain/tiered_gates.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:test/test.dart';

typedef _Reply = Future<GateOutcome> Function(List<String> args);

class _FakeGates implements Gates {
  _FakeGates([this.reply]);

  final _Reply? reply;
  final List<List<String>> calls = <List<String>>[];

  @override
  Future<GateOutcome> run(List<String> args, {bool device = false}) {
    calls.add(args);
    final _Reply? answer = reply;
    return answer == null
        ? Future<GateOutcome>.value(GateOutcome(0, <String, Object?>{}, ''))
        : answer(args);
  }
}

GateOutcome _green(Map<String, Object?> json, [String raw = '']) =>
    GateOutcome(0, <String, Object?>{'ok': true, ...json}, raw);

GateOutcome _red(Map<String, Object?> json, [String raw = '']) =>
    GateOutcome(1, <String, Object?>{'ok': false, ...json}, raw);

Future<GateOutcome> _merged({
  required GateOutcome sandbox,
  required GateOutcome remote,
}) {
  final TieredGates tiered = TieredGates(
    sandboxed: _FakeGates((_) async => sandbox),
    direct: _FakeGates((_) async => remote),
  );
  return tiered.run(<String>['chain-tests', 'topic', '01', '--base=x']);
}

void main() {
  group('routing', () {
    test('remote-tests, platform-builds and route-walk run direct, not in '
        'the sandbox (V3)', () async {
      final _FakeGates sandbox = _FakeGates();
      final _FakeGates direct = _FakeGates();
      final TieredGates tiered = TieredGates(
        sandboxed: sandbox,
        direct: direct,
      );

      await tiered.run(<String>['remote-tests', 'topic', '01']);
      await tiered.run(<String>['platform-builds', 'topic', '01']);
      await tiered.run(<String>['route-walk', 'topic', '01']);

      expect(direct.calls, <List<String>>[
        <String>['remote-tests', 'topic', '01'],
        <String>['platform-builds', 'topic', '01'],
        <String>['route-walk', 'topic', '01'],
      ]);
      expect(sandbox.calls, isEmpty);
    });

    test(
      'chain-gate, chain-lint and green run in the sandbox only (V3)',
      () async {
        final _FakeGates sandbox = _FakeGates();
        final _FakeGates direct = _FakeGates();
        final TieredGates tiered = TieredGates(
          sandboxed: sandbox,
          direct: direct,
        );

        await tiered.run(<String>['chain-gate', 'topic', '01', '--base=x']);
        await tiered.run(<String>['chain-lint', 'topic', '01', '--base=x']);
        await tiered.run(<String>['green', 'topic', '01']);

        expect(sandbox.calls, hasLength(3));
        expect(sandbox.calls.first.first, 'chain-gate');
        expect(direct.calls, isEmpty);
      },
    );
  });

  test('chain-tests runs the sandboxed chain-gate with --skip-static and the '
      'direct remote-tests at the same time (V3)', () async {
    final Completer<GateOutcome> sandboxReply = Completer<GateOutcome>();
    final Completer<GateOutcome> directReply = Completer<GateOutcome>();
    final _FakeGates sandbox = _FakeGates((_) => sandboxReply.future);
    final _FakeGates direct = _FakeGates((_) => directReply.future);
    final TieredGates tiered = TieredGates(sandboxed: sandbox, direct: direct);

    final Future<GateOutcome> run = tiered.run(<String>[
      'chain-tests',
      'topic',
      '01',
      '--base=x',
      '--no-cache',
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(sandbox.calls, <List<String>>[
      <String>[
        'chain-gate',
        'topic',
        '01',
        '--base=x',
        '--skip-static',
        '--no-cache',
      ],
    ]);
    expect(direct.calls, <List<String>>[
      <String>['remote-tests', 'topic', '01'],
    ]);

    sandboxReply.complete(_green(<String, Object?>{}));
    directReply.complete(_green(<String, Object?>{}));
    expect((await run).ok, isTrue);
  });

  test('the merged exit code is the larger of the two legs (V3)', () async {
    expect(
      (await _merged(
        sandbox: _green(<String, Object?>{}),
        remote: GateOutcome(2, <String, Object?>{'ok': false}, ''),
      )).exitCode,
      2,
    );
    expect(
      (await _merged(
        sandbox: GateOutcome(1, <String, Object?>{'ok': false}, ''),
        remote: _green(<String, Object?>{}),
      )).exitCode,
      1,
    );
  });

  test(
    'the merged gate is chain-tests, ok only when both legs are ok (V3)',
    () async {
      final GateOutcome both = await _merged(
        sandbox: _green(<String, Object?>{'summary': 'chain ok'}),
        remote: _green(<String, Object?>{'summary': 'remote-tests green: mac'}),
      );
      expect(both.ok, isTrue);
      expect(both.json['ok'], isTrue);
      expect(both.json['gate'], 'chain-tests');

      final GateOutcome remoteRed = await _merged(
        sandbox: _green(<String, Object?>{'summary': 'chain ok'}),
        remote: _red(<String, Object?>{'summary': 'failed: test:win'}),
      );
      expect(remoteRed.ok, isFalse);
      expect(remoteRed.json['ok'], isFalse);
    },
  );

  test('the merged summary joins both summaries with "; " (V3)', () async {
    final GateOutcome g = await _merged(
      sandbox: _green(<String, Object?>{'summary': 'chain ok'}),
      remote: _red(<String, Object?>{'summary': 'failed: test:win'}),
    );
    expect(g.json['summary'], 'chain ok; failed: test:win');
  });

  test(
    'checks, details and failing_packages are the union of both legs (V3)',
    () async {
      final GateOutcome g = await _merged(
        sandbox: _green(<String, Object?>{
          'checks': <String, bool>{'test': true},
          'details': <String, String>{'test': 'linux ok'},
          'failing_packages': <String, Object?>{},
        }),
        remote: _red(<String, Object?>{
          'checks': <String, bool>{'test:win': false, 'test:mac': true},
          'details': <String, String>{'test:win': 'win tail'},
          'failing_packages': <String, Object?>{
            'win:packages/demo': <String>['a fails'],
          },
        }),
      );
      expect(g.json['checks'], <String, bool>{
        'test': true,
        'test:win': false,
        'test:mac': true,
      });
      expect(g.json['details'], <String, String>{
        'test': 'linux ok',
        'test:win': 'win tail',
      });
      expect(g.json['failing_packages'], <String, Object?>{
        'win:packages/demo': <String>['a fails'],
      });
    },
  );

  test(
    'keys other than the merged ones come from the chain-gate leg (V3)',
    () async {
      final GateOutcome g = await _merged(
        sandbox: _green(<String, Object?>{
          'packages_run': 3,
          'cached': <String>[],
        }),
        remote: _green(<String, Object?>{'packages_run': 9}),
      );
      expect(g.json['packages_run'], 3);
    },
  );

  test(
    'unreachable is taken from the remote leg and reported as a list (V3)',
    () async {
      final GateOutcome g = await _merged(
        sandbox: _green(<String, Object?>{}),
        remote: _red(<String, Object?>{
          'unreachable': <String>['mac'],
        }),
      );
      expect(g.json['unreachable'], <String>['mac']);
      expect(g.ok, isFalse);
    },
  );

  test(
    'a merged outcome without unreachable hosts has no unreachable key (V3)',
    () async {
      final GateOutcome g = await _merged(
        sandbox: _green(<String, Object?>{}),
        remote: _green(<String, Object?>{}),
      );
      expect(g.json, isNot(contains('unreachable')));
    },
  );

  test('the merged raw output holds both legs raw output (V3)', () async {
    final GateOutcome g = await _merged(
      sandbox: _green(<String, Object?>{}, 'LINUX-TAIL'),
      remote: _red(<String, Object?>{}, 'WIN-TAIL'),
    );
    expect(g.raw, contains('LINUX-TAIL'));
    expect(g.raw, contains('WIN-TAIL'));
  });

  group('merged exit codes', () {
    test('both legs ok merge to 0', () async {
      expect(
        (await _merged(
          sandbox: _green(<String, Object?>{}),
          remote: _green(<String, Object?>{}),
        )).exitCode,
        0,
      );
    });

    test(
      'a leg that exited 1 merges to 1, even when the other leg is broken',
      () async {
        expect(
          (await _merged(
            sandbox: GateOutcome(2, <String, Object?>{}, 'crash'),
            remote: _red(<String, Object?>{}),
          )).exitCode,
          1,
        );
        expect(
          (await _merged(
            sandbox: _red(<String, Object?>{}),
            remote: GateOutcome(2, <String, Object?>{}, 'crash'),
          )).exitCode,
          1,
        );
        expect(
          (await _merged(
            sandbox: GateOutcome(
              ProcResult.timedOutCode,
              <String, Object?>{},
              '',
            ),
            remote: _red(<String, Object?>{}),
          )).exitCode,
          1,
        );
      },
    );

    test(
      'a timeout on either leg merges to 124 when no leg exited 1',
      () async {
        expect(
          (await _merged(
            sandbox: GateOutcome(
              ProcResult.timedOutCode,
              <String, Object?>{},
              '',
            ),
            remote: _green(<String, Object?>{}),
          )).exitCode,
          ProcResult.timedOutCode,
        );
        expect(
          (await _merged(
            sandbox: _green(<String, Object?>{}),
            remote: GateOutcome(
              ProcResult.timedOutCode,
              <String, Object?>{},
              '',
            ),
          )).exitCode,
          ProcResult.timedOutCode,
        );
        expect(
          (await _merged(
            sandbox: GateOutcome(
              ProcResult.timedOutCode,
              <String, Object?>{},
              '',
            ),
            remote: GateOutcome(2, <String, Object?>{}, 'crash'),
          )).exitCode,
          ProcResult.timedOutCode,
        );
      },
    );

    test('otherwise the merged exit is the larger code', () async {
      expect(
        (await _merged(
          sandbox: GateOutcome(2, <String, Object?>{}, 'crash'),
          remote: _green(<String, Object?>{}),
        )).exitCode,
        2,
      );
    });
  });

  group('a broken leg', () {
    test(
      'its error is set on the merged outcome and named in the summary',
      () async {
        final GateOutcome g = await _merged(
          sandbox: _green(<String, Object?>{'summary': 'chain ok'}),
          remote: GateOutcome(2, <String, Object?>{'error': 'ssh: kaboom'}, ''),
        );

        expect(g.exitCode, 2);
        expect(g.json['error'], contains('kaboom'));
        expect(g.json['summary'], contains('kaboom'));
      },
    );

    test('with no error key, the tail of its raw output is named in the '
        'summary and set as the error', () async {
      final GateOutcome g = await _merged(
        sandbox: _green(<String, Object?>{'summary': 'chain ok'}),
        remote: GateOutcome(
          2,
          <String, Object?>{},
          'Segmentation fault while starting\nRAW-BOOM-LINE',
        ),
      );

      expect(g.json['error'], isNotNull);
      expect(g.json['error'], contains('RAW-BOOM-LINE'));
      expect(g.json['summary'], contains('RAW-BOOM-LINE'));
    });
  });

  test(
    'the merged feedback carries the failing host tail from details',
    () async {
      final GateOutcome g = await _merged(
        sandbox: _green(<String, Object?>{'summary': 'chain ok'}),
        remote: _red(<String, Object?>{
          'summary': 'failed: test:win',
          'checks': <String, bool>{'test:win': false},
          'details': <String, String>{'test:win': 'WIN-TAIL: Expected: 3'},
        }),
      );

      expect(g.feedback, contains('WIN-TAIL: Expected: 3'));
    },
  );

  group('merge details', () {
    test('the summary is the remote summary alone when the chain leg has '
        'none', () async {
      final GateOutcome g = await _merged(
        sandbox: _green(<String, Object?>{}),
        remote: _red(<String, Object?>{'summary': 'failed: test:win'}),
      );
      expect(g.json['summary'], 'failed: test:win');
    });

    test('with no summaries and no broken leg, the summary is empty and no '
        'error key is set', () async {
      final GateOutcome g = await _merged(
        sandbox: _green(<String, Object?>{}),
        remote: _green(<String, Object?>{}),
      );
      expect(g.json['summary'], '');
      expect(g.json, isNot(contains('error')));
    });

    test('the errors of two broken legs are joined by a newline in leg '
        'order', () async {
      final GateOutcome g = await _merged(
        sandbox: GateOutcome(2, <String, Object?>{'error': 'chain boom'}, ''),
        remote: GateOutcome(2, <String, Object?>{'error': 'remote boom'}, ''),
      );
      expect(g.json['error'], 'chain boom\nremote boom');
      expect(g.json['summary'], 'error: chain boom; error: remote boom');
    });

    test('a broken chain leg with no error key names the tail of its raw '
        'output', () async {
      final GateOutcome g = await _merged(
        sandbox: GateOutcome(2, <String, Object?>{}, 'CHAIN-BOOM'),
        remote: _green(<String, Object?>{}),
      );
      expect(g.json['error'], 'CHAIN-BOOM');
      expect(g.json['summary'], 'error: CHAIN-BOOM');
    });

    test('two broken legs merge to the larger exit code', () async {
      final GateOutcome g = await _merged(
        sandbox: GateOutcome(2, <String, Object?>{}, 'crash'),
        remote: GateOutcome(3, <String, Object?>{}, 'crash'),
      );
      expect(g.exitCode, 3);
    });

    test('failing_packages is set only when a leg has it, and from either '
        'leg', () async {
      final GateOutcome none = await _merged(
        sandbox: _green(<String, Object?>{}),
        remote: _green(<String, Object?>{}),
      );
      expect(none.json, isNot(contains('failing_packages')));

      final GateOutcome remoteOnly = await _merged(
        sandbox: _green(<String, Object?>{}),
        remote: _red(<String, Object?>{
          'failing_packages': <String, Object?>{'win:x': <String>[]},
        }),
      );
      expect(remoteOnly.json['failing_packages'], <String, Object?>{
        'win:x': <String>[],
      });
    });

    test('unreachable comes only from the remote leg, and an empty list is '
        'dropped', () async {
      final GateOutcome chainOnly = await _merged(
        sandbox: _red(<String, Object?>{
          'unreachable': <String>['linux'],
        }),
        remote: _green(<String, Object?>{}),
      );
      expect(chainOnly.json, isNot(contains('unreachable')));

      final GateOutcome emptyRemote = await _merged(
        sandbox: _green(<String, Object?>{}),
        remote: _green(<String, Object?>{'unreachable': <String>[]}),
      );
      expect(emptyRemote.json, isNot(contains('unreachable')));
    });

    test('a non-list unreachable on the remote leg is not reported', () async {
      final GateOutcome g = await _merged(
        sandbox: _green(<String, Object?>{}),
        remote: _red(<String, Object?>{'unreachable': 'mac'}),
      );
      expect(g.json, isNot(contains('unreachable')));
    });

    test('the merged gate is chain-tests even when the chain leg reports '
        'another gate', () async {
      final GateOutcome g = await _merged(
        sandbox: _green(<String, Object?>{'gate': 'chain-gate'}),
        remote: _green(<String, Object?>{}),
      );
      expect(g.json['gate'], 'chain-tests');
    });
  });
}
