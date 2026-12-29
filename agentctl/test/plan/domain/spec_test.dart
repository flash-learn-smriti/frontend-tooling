import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

const String _kStep =
    '---\nid: 01-01\npackages: [smriti]\ntdd: strict\n---\n# 01-01\n';

Workspace _newWs() =>
    Workspace('/w', RecordingShell(), files: MemoryFileStore());

void main() {
  group('Plan.load', () {
    test('throws for a topic with no spec directory', () {
      expect(
        () => Plan.load(_newWs(), 'topic'),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            'no such spec: docs/specs/topic',
          ),
        ),
      );
    });

    test(
      'reports the missing requirements, plan and chains, in that order',
      () {
        final Workspace ws = _newWs()
          ..write('docs/specs/topic/notes/a.md', 'x');
        expect(Plan.load(ws, 'topic').issues, <String>[
          'docs/specs/topic/requirements.md is missing',
          'docs/specs/topic/plan.md is missing',
          'docs/specs/topic/chains/ is missing',
        ]);
      },
    );

    test('reads self_hosting from requirements frontmatter, default false', () {
      final Workspace on = _newWs()
        ..write(
          'docs/specs/topic/requirements.md',
          '---\nself_hosting: true\n---\n',
        );
      expect(Plan.load(on, 'topic').selfHosting, isTrue);

      final Workspace off = _newWs()
        ..write(
          'docs/specs/topic/requirements.md',
          '---\nself_hosting: false\n---\n',
        );
      expect(Plan.load(off, 'topic').selfHosting, isFalse);

      final Workspace none = _newWs()
        ..write('docs/specs/topic/requirements.md', '# no frontmatter\n');
      expect(Plan.load(none, 'topic').selfHosting, isFalse);
    });

    test('collects decision ids from plan.md rows and reads the format', () {
      final Workspace ws = _newWs()
        ..write(
          'docs/specs/topic/plan.md',
          '---\nformat: 4\n---\n| D1 | one |\n| **D2** | two |\n| D | none |\n',
        );
      final Plan plan = Plan.load(ws, 'topic');
      expect(plan.format, 4);
      expect(plan.decisions, <String>{'D1', 'D2'});
    });

    test('format defaults to 1 without a declared format', () {
      final Workspace ws = _newWs()
        ..write('docs/specs/topic/plan.md', '# plan\n');
      expect(Plan.load(ws, 'topic').format, 1);
    });

    test('loads NN-slug chain directories and their step files, reporting '
        'the rest', () {
      final Workspace ws = _newWs()
        ..write('docs/specs/topic/requirements.md', '')
        ..write('docs/specs/topic/plan.md', '')
        ..write('docs/specs/topic/chains/01-data-layer/01-01-a.md', _kStep)
        ..write('docs/specs/topic/chains/01-data-layer/notes.txt', 'x')
        ..write('docs/specs/topic/chains/02-api/bad.md', _kStep)
        ..write('docs/specs/topic/chains/bogus/01-01-a.md', _kStep);
      final Plan plan = Plan.load(ws, 'topic');
      expect(plan.issues, <String>[
        'docs/specs/topic/chains/02-api/bad.md: step file is not CC-SS-slug.md',
        'chain dir "bogus" is not NN-slug',
      ]);
      expect(plan.chains.map((Chain c) => c.name), <String>[
        '01-data-layer',
        '02-api',
      ]);
      expect(plan.chains.first.tag, '01');
      expect(plan.chains.first.steps.map((Step s) => s.path), <String>[
        'docs/specs/topic/chains/01-data-layer/01-01-a.md',
      ]);
      expect(plan.chains.last.steps, isEmpty);
    });
  });

  group('Plan and Chain lookups', () {
    final Step first = Step.parse(
      'docs/specs/topic/chains/01-a/01-01-a.md',
      _kStep,
    );
    final Plan plan = Plan(
      'topic',
      'docs/specs/topic',
      <Chain>[
        Chain(1, 'docs/specs/topic/chains/01-a', <Step>[first]),
      ],
      <String>{},
      <String>[],
    );

    test('chain finds a chain by number', () {
      expect(plan.chain(1).dir, 'docs/specs/topic/chains/01-a');
    });

    test('chain throws for an unknown number', () {
      expect(
        () => plan.chain(2),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            'topic has no chain 2',
          ),
        ),
      );
    });

    test('step finds a step by id and throws for an unknown one', () {
      expect(
        plan.step('01-01').path,
        'docs/specs/topic/chains/01-a/01-01-a.md',
      );
      expect(
        () => plan.step('01-09'),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            'topic has no step 01-09',
          ),
        ),
      );
    });

    test('spec paths and chain tags are derived from the topic and number', () {
      expect(Plan.dirOf('topic'), 'docs/specs/topic');
      expect(plan.requirements, 'docs/specs/topic/requirements.md');
      expect(Chain(3, 'x', const <Step>[]).tag, '03');
    });

    test('Chain.isHuman needs every step to be human', () {
      final Step human = Step.parse(
        'p',
        '---\nid: 01-01\nrunner: human\n---\n',
      );
      final Step agent = Step.parse('p', '---\nid: 01-02\n---\n');
      expect(Chain(1, 'd', const <Step>[]).isHuman, isFalse);
      expect(Chain(1, 'd', <Step>[human]).isHuman, isTrue);
      expect(Chain(1, 'd', <Step>[human, agent]).isHuman, isFalse);
    });
  });
}
