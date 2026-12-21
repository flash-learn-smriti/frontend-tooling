import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/presentation/commands/migrate_notes_command.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../../support/command_harness.dart';
import '../../../support/fake_github.dart';

const String _kDir = '/w/docs/specs/topic';

void main() {
  late CommandHarness harness;
  late FakeGitHub github;

  setUp(() {
    harness = CommandHarness();
    github = FakeGitHub();
    GetIt.instance.registerSingleton<GitHubRepositoryInterface>(github);
  });
  tearDown(GetIt.instance.reset);

  void writeSpec(String requirements) {
    harness.files
      ..write(
        '$_kDir/plan.md',
        '---\ntopic: topic\n---\n# Plan\n\n## Decisions\n\n'
            '| # | Topic | Decision |\n|---|---|---|\n'
            '| D1 | Scope | Only the command. *(planner)* |\n',
      )
      ..write('$_kDir/requirements.md', requirements);
  }

  test("migrate-notes without a topic exits 2 with 'migrate-notes: missing "
      "<topic>'", () async {
    expect(await harness.dispatch(MigrateNotesCommand(), <String>[]), 2);
    expect(harness.firstErrorLine, 'migrate-notes: missing <topic>');
  });

  test('migrate-notes topic exits 2 with the not-merged refusal when '
      'GitHub has no merged PR (A8)', () async {
    writeSpec('# Requirements\n\n- **A1** — Given x\n');

    expect(await harness.dispatch(MigrateNotesCommand(), <String>['topic']), 2);
    expect(
      harness.firstErrorLine,
      'feat-topic is not merged into dev; pass --force to migrate anyway',
    );
  });

  test('migrate-notes topic --force exits 2 naming the conflicting note '
      'without asking GitHub (A7, A8)', () async {
    writeSpec('# Requirements\n\n- **A1** — Given x\n');
    harness.files.write(
      '$_kDir/notes/a1_old.md',
      '---\ntags:\n  - spec-note\ntopic: topic\nkind: behaviour\nid: A1\n'
          '---\n# A1 · Old\n',
    );

    expect(
      await harness.dispatch(MigrateNotesCommand(), <String>[
        'topic',
        '--force',
      ]),
      2,
    );
    expect(
      harness.firstErrorLine,
      'docs/specs/topic/notes/a1_old.md: already declares A1',
    );
    expect(github.calls, isEmpty);
  });

  test('migrate-notes on a folder without plan.md exits 2 with the '
      'not-a-spec error (A9)', () async {
    harness.files.write('$_kDir/requirements.md', '# Req');

    expect(await harness.dispatch(MigrateNotesCommand(), <String>['topic']), 2);
    expect(
      harness.firstErrorLine,
      'docs/specs/topic is not a spec: no plan.md',
    );
    expect(github.calls, isEmpty);
  });
}
