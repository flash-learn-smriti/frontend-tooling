import 'dart:convert';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:test/test.dart';

String _json(LedgerRow row) => jsonEncode(row.toJson());

const Usage _kUsage = Usage(input: 1, output: 2, cacheRead: 3, cacheWrite: 4);
const String _kUsageJson =
    '{"input":1,"output":2,"cache_read":3,"cache_write":4,"total":10}';

void main() {
  test('a normal agent row writes null status, usage, double cost_usd and context (A6)', () {
    expect(
      _json(
        const LedgerRow.agent(
          launch: 'l-1',
          key: '01-02/green',
          role: 'implementer',
          rung: 2,
          attempt: 1,
          model: 'sonnet',
          effort: 'high',
          session: 's-1',
          subtype: 'success',
          turns: 12,
          durationMs: 34000,
          usage: _kUsage,
          costUsd: 0.012,
          calls: 5,
          firstContext: 100,
          peakContext: 900,
        ),
      ),
      '{"kind":"agent","launch":"l-1","key":"01-02/green",'
      '"role":"implementer","rung":2,"attempt":1,"model":"sonnet",'
      '"effort":"high","session":"s-1","subtype":"success","status":null,'
      '"turns":12,"duration_ms":34000,"usage":$_kUsageJson,"cost_usd":0.012,'
      '"calls":5,"context":{"first":100,"peak":900}}',
    );
  });

  test('an agent row with tools and denials writes them last, in the given '
      'order (A6)', () {
    expect(
      _json(
        const LedgerRow.agent(
          launch: 'l-1',
          key: '01-02/red',
          role: 'test-writer',
          rung: 1,
          attempt: 2,
          model: 'opus',
          effort: 'medium',
          session: 's-2',
          subtype: 'error_max_turns',
          status: 'killed',
          tools: <String, int>{'Read': 4, 'Bash': 2},
          denials: <String>['Write', 'Edit'],
        ),
      ),
      '{"kind":"agent","launch":"l-1","key":"01-02/red","role":"test-writer",'
      '"rung":1,"attempt":2,"model":"opus","effort":"medium","session":"s-2",'
      '"subtype":"error_max_turns","status":"killed","turns":0,'
      '"duration_ms":0,"usage":{"input":0,"output":0,"cache_read":0,'
      '"cache_write":0,"total":0},"cost_usd":0.0,"calls":0,'
      '"context":{"first":0,"peak":0},"tools":{"Read":4,"Bash":2},'
      '"denials":["Write","Edit"]}',
    );
  });

  test('a reconciled agent row uses the reconcile key order and writes its '
      'cost_usd (A6, W78)', () {
    expect(
      _json(
        const LedgerRow.agent(
          launch: 'l-3',
          key: '01-02/green',
          role: 'implementer',
          rung: 2,
          attempt: 1,
          model: 'sonnet',
          effort: 'high',
          session: 's-3',
          subtype: 'reconciled',
          usage: _kUsage,
          costUsd: 0.25,
          calls: 7,
          reconciled: true,
        ),
      ),
      '{"kind":"agent","key":"01-02/green","role":"implementer","rung":2,'
      '"attempt":1,"model":"sonnet","effort":"high","session":"s-3",'
      '"launch":"l-3","subtype":"reconciled","usage":$_kUsageJson,'
      '"cost_usd":0.25,"calls":7}',
    );
  });

  test('gate omits an empty key and absent package counts and writes them '
      'when present (A6)', () {
    expect(
      _json(
        const LedgerRow.gate(
          gate: 'red agentctl_filesys 01-02',
          ok: false,
          exit: 1,
          summary: 'tests do not compile',
          seconds: 12,
        ),
      ),
      '{"kind":"gate","gate":"red agentctl_filesys 01-02","ok":false,'
      '"exit":1,"summary":"tests do not compile","seconds":12}',
    );
    expect(
      _json(
        const LedgerRow.gate(
          gate: 'check agentctl_filesys 01-02',
          key: '01-02/check',
          ok: true,
          exit: 0,
          summary: 'ok',
          seconds: 40,
          packagesRun: 3,
          packagesCached: 9,
        ),
      ),
      '{"kind":"gate","gate":"check agentctl_filesys 01-02",'
      '"key":"01-02/check","ok":true,"exit":0,"summary":"ok","seconds":40,'
      '"packages_run":3,"packages_cached":9}',
    );
  });

  test('halt writes infra only when true; ruling, verdict and deferred '
      'encode in order (A6)', () {
    expect(
      _json(
        const LedgerRow.halt(where: '01-02/red', reason: 'why', step: '01-02'),
      ),
      '{"kind":"halt","where":"01-02/red","reason":"why","step":"01-02"}',
    );
    expect(
      _json(
        const LedgerRow.halt(
          where: '01-02/red',
          reason: 'offline',
          step: '01-02',
          infra: true,
        ),
      ),
      '{"kind":"halt","where":"01-02/red","reason":"offline","step":"01-02",'
      '"infra":true}',
    );
    expect(
      _json(const LedgerRow.ruling(step: '01-02', verdict: 'upheld')),
      '{"kind":"ruling","step":"01-02","verdict":"upheld"}',
    );
    expect(
      _json(
        const LedgerRow.verdict(
          stage: 'quality',
          id: 'Q1',
          refuted: false,
          source: 'reviewer',
        ),
      ),
      '{"kind":"verdict","stage":"quality","id":"Q1","refuted":false,'
      '"source":"reviewer"}',
    );
    expect(
      _json(
        const LedgerRow.deferred(stage: 'quality', id: 'Q2', reason: 'later'),
      ),
      '{"kind":"deferred","stage":"quality","id":"Q2","reason":"later"}',
    );
  });

  test('lesson_dropped keeps the entry map as given; retry, reverted and '
      'redacted encode in order (A6)', () {
    expect(
      _json(
        const LedgerRow.lessonDropped(
          reason: 'no tag',
          entry: <String, Object?>{'what_went_wrong': 'x', 'tag': null, 'n': 2},
        ),
      ),
      '{"kind":"lesson_dropped","reason":"no tag",'
      '"entry":{"what_went_wrong":"x","tag":null,"n":2}}',
    );
    expect(
      _json(const LedgerRow.retry(what: 'git push', attempts: 3, seconds: 14)),
      '{"kind":"retry","what":"git push","attempts":3,"seconds":14}',
    );
    expect(
      _json(const LedgerRow.reverted(paths: <String>['b.dart', 'a.dart'])),
      '{"kind":"reverted","paths":["b.dart","a.dart"]}',
    );
    expect(
      _json(
        const LedgerRow.redacted(
          where: 'brief',
          names: <String>['TOKEN', 'KEY'],
        ),
      ),
      '{"kind":"redacted","where":"brief","names":["TOKEN","KEY"]}',
    );
  });

  test('a verdict writes category, title, file and rule after source when set '
      '(#920)', () {
    expect(
      _json(
        const LedgerRow.verdict(
          stage: 'quality',
          id: 'Q1',
          refuted: false,
          source: 'B1',
          category: 'tests',
          title: 'T',
          file: 'a.dart',
          rule: 'judgment',
        ),
      ),
      '{"kind":"verdict","stage":"quality","id":"Q1","refuted":false,'
      '"source":"B1","category":"tests","title":"T","file":"a.dart",'
      '"rule":"judgment"}',
    );
  });

  test('a verdict without the four finding fields omits category, title, file '
      'and rule (#920)', () {
    final Map<String, Object?> json = const LedgerRow.verdict(
      stage: 'quality',
      id: 'Q1',
      refuted: false,
      source: 'reviewer',
    ).toJson();
    expect(json.containsKey('category'), isFalse);
    expect(json.containsKey('title'), isFalse);
    expect(json.containsKey('file'), isFalse);
    expect(json.containsKey('rule'), isFalse);
  });

  test('amendment encodes step, sha and summary and round-trips', () {
    const LedgerRow row = LedgerRow.amendment(
      step: '01-02',
      sha: 'abc12345',
      summary: 'widen files',
    );
    expect(
      _json(row),
      '{"kind":"amendment","step":"01-02","sha":"abc12345",'
      '"summary":"widen files"}',
    );
    expect(
      LedgerRow.fromJson(jsonDecode(_json(row)) as Map<String, Object?>),
      row,
    );
  });
}
