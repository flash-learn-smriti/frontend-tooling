import 'dart:io';

import 'package:agentctl/src/gates/presentation/docs_check.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

// The retired folders, never spelled with their slash (see docs_check.dart).
const _retiredDocs = 'agent_docs';
const _retiredSpecs = 'specs';

const _source = '''
---
url: https://example.com
captured: 2026-09-29
kind: article
tags:
  - source
informs:
  - "[[a]]"
---
# Example
''';

const _milestone = '''
---
tags:
  - milestone
slug: m
title: M
start: 2026-10-01
features: []
---
# M
''';

/// A small vault that passes every rule.
const _valid = {
  'docs/home.md':
      'Start at [[a]], and [[b#Second heading]]. Specs: `$_retiredSpecs/<topic>/`.\n',
  'docs/guides/a.md':
      '# A\n\nSee [[b|the b guide]], [[#A]], [[specs/t/plan|plan]], '
      '![[guides/assets/x.png]], ![[x.excalidraw]], [[m.canvas]] and '
      '![[d.base]].\n\n```\n[[not-a-link]]\n```\n\nInline `[[nope]]` too.\n',
  'docs/guides/b.md': '# B\n\n<!-- e.g. [[gone]]\n     or [[gone-too]] -->\n## Second heading\n',
  'docs/guides/assets/x.png': 'png',
  'docs/guides/assets/x.excalidraw.md': '# Excalidraw Data\n[[ignored]]\n',
  'docs/guides/assets/x.excalidraw.svg': '<svg/>',
  'docs/sources/example.md': _source,
  'docs/milestones/m.md': _milestone,
  'docs/bases/d.base': 'views: []\n',
  'docs/maps/m.canvas':
      '{"nodes":[{"id":"1","type":"file","file":"guides/a.md"}],"edges":[]}',
  'docs/lessons/planner.md': '# Lessons: planner\n',
  'docs/specs/t/plan.md': '| D1 | x | y |\n',
  'docs/specs/t/requirements.md': 'Plan: [[specs/t/plan|plan]].\n',
  'docs/specs/t/chains/01-a/01-01-x.md': '---\nid: 01-01\n---\n',
  'docs/specs/u/plan.md': 'Other plan.\n',
  'docs/_templates/source.md': '[[{{title}}]]\n',
  'docs/.obsidian/app.json': '{}',
  'README.md':
      'Docs live in docs/specs/ and docs/guides/; history: '
      '`git show abc123:specs/old/plan.md`.\n',
};

void main() {
  late Directory dir;
  late Workspace ws;

  Future<List<String>> issues([Map<String, String?> changes = const {}]) async {
    for (final e in {..._valid, ...changes}.entries) {
      final f = File('${dir.path}/${e.key}');
      if (e.value == null) {
        if (f.existsSync()) f.deleteSync();
      } else {
        f
          ..parent.createSync(recursive: true)
          ..writeAsStringSync(e.value!);
      }
    }
    final r = await docsCheck(
      ws,
      GitRepository(ws, InfraRetry(clock: const SystemClock())),
    );
    final list = (r.details['issues']! as List).cast<String>();
    expect(r.ok, list.isEmpty);
    return list;
  }

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('docs_check_');
    ws = Workspace(dir.path, const IoShell(), files: const IoFileStore());
    await ws.run('git', ['init', '-q']);
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('a vault that follows every rule passes', () async {
    expect(await issues(), isEmpty);
  });

  test('reports unresolved, ambiguous and missing-heading links', () async {
    expect(
      await issues({
        'docs/guides/b.md': '# B\n\n[[missing]] [[plan]] [[a#Nope]]\n',
      }),
      unorderedEquals([
        'docs/guides/b.md: [[missing]] does not resolve',
        'docs/guides/b.md: [[plan]] is ambiguous (docs/specs/t/plan.md, '
            'docs/specs/u/plan.md); qualify it with its path',
        'docs/guides/b.md: [[a#Nope]] has no heading "Nope"',
        'docs/home.md: [[b#Second heading]] has no heading "Second heading"',
      ]),
    );
  });

  test('note names outside specs must be unique', () async {
    expect(
      await issues({'docs/workflow/b.md': '# Another B\n'}),
      contains('duplicate note name "b": docs/guides/b.md, docs/workflow/b.md'),
    );
  });

  test('enforces where files may live', () async {
    expect(
      await issues({
        'docs/stray.png': 'png',
        'docs/guides/loose.pdf': 'pdf',
        'docs/notes.md': '# Root note\n',
        'docs/misc/c.md': '# C\n',
        'docs/guides/e.base': 'views: []\n',
        'docs/guides/f.canvas': '{"nodes":[]}',
        'docs/guides/assets/y.excalidraw.md': '# Excalidraw Data\n',
        'docs/specs/t/chains/01-a/notes.md': '# Scratch\n',
      }),
      unorderedEquals([
        'docs/stray.png: attachments belong in an assets/ folder',
        'docs/stray.png: only home.md may sit at the vault root',
        'docs/guides/loose.pdf: attachments belong in an assets/ folder',
        'docs/notes.md: only home.md may sit at the vault root',
        'docs/misc: unknown top-level folder '
            '(allowed: _templates, bases, guides, lessons, maps, '
            'milestones, sources, specs, workflow)',
        'docs/guides/e.base: .base files belong in bases/',
        'docs/guides/f.canvas: canvases belong in maps/',
        'docs/guides/assets/y.excalidraw.md: drawing has no exported '
            'y.excalidraw.svg beside it',
        'docs/specs/t/chains/01-a/notes.md: chain folders hold only '
            'CC-SS-slug.md step files',
      ]),
    );
  });

  test('sources need their frontmatter', () async {
    expect(
      await issues({
        'docs/sources/example.md': _source
            .replaceFirst('captured: 2026-09-29\n', '')
            .replaceFirst('kind: article', 'kind: tweet'),
      }),
      unorderedEquals([
        'docs/sources/example.md: frontmatter is missing "captured"',
        'docs/sources/example.md: kind "tweet" is not one of '
            'article, doc, paper, probe, video',
      ]),
    );
  });

  test('a note in milestones is allowed', () async {
    expect(
      await issues({
        'docs/milestones/other.md': _milestone
            .replaceAll('slug: m', 'slug: other')
            .replaceAll('title: M', 'title: Other'),
      }),
      isEmpty,
    );
  });

  test(
    'a milestone note without slug, start or the milestone tag is flagged',
    () async {
      expect(
        await issues({
          'docs/milestones/m.md': _milestone
              .replaceFirst('slug: m\n', '')
              .replaceFirst('start: 2026-10-01\n', '')
              .replaceFirst('  - milestone\n', '  - other\n'),
        }),
        unorderedEquals([
          'docs/milestones/m.md: frontmatter is missing "slug"',
          'docs/milestones/m.md: frontmatter is missing "start"',
          'docs/milestones/m.md: tags must include "milestone"',
        ]),
      );
    },
  );

  test('canvas file nodes must exist', () async {
    expect(
      await issues({
        'docs/maps/m.canvas':
            '{"nodes":[{"id":"1","type":"file","file":"guides/gone.md"}]}',
      }),
      ['docs/maps/m.canvas: file node "guides/gone.md" does not exist'],
    );
  });

  test('flags paths to the retired spec and agent doc folders', () async {
    expect(
      await issues({
        'README.md':
            'Read $_retiredDocs/testing.md and $_retiredSpecs/x/plan.md, '
            'not docs/specs/x.\n',
      }),
      [
        'README.md:1: "$_retiredDocs/" was retired; docs live under docs/',
        'README.md:1: "$_retiredSpecs/" was retired; specs live under docs/specs/',
      ],
    );
  });

  test('a spec note link path is not a retired folder', () async {
    expect(
      await issues({
        'tool/x.dart': "const link = 'specs/topic/notes/foo_bar';\n",
      }),
      isEmpty,
    );
  });
}
