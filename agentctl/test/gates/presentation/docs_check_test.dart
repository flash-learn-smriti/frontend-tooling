import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/docs_check.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/host_profiles.dart';

const String _kRetiredDocs = 'agent_docs';
const String _kRetiredSpecs = 'specs';

const String _kSource = '''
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

const String _kMilestone = '''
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

const Map<String, String> _kValid = <String, String>{
  'docs/home.md':
      'Start at [[a]], and [[b#Second heading]]. Specs: `$_kRetiredSpecs/<topic>/`.\n',
  'docs/guides/a.md':
      '# A\n\nSee [[b|the b guide]], [[#A]], [[specs/t/plan|plan]], '
      '![[guides/assets/x.png]], ![[x.excalidraw]], [[m.canvas]] and '
      '![[d.base]].\n\n```\n[[not-a-link]]\n```\n\nInline `[[nope]]` too.\n',
  'docs/guides/b.md': '# B\n\n<!-- e.g. [[gone]]\n     or [[gone-too]] -->\n## Second heading\n',
  'docs/guides/assets/x.png': 'png',
  'docs/guides/assets/x.excalidraw.md': '# Excalidraw Data\n[[ignored]]\n',
  'docs/guides/assets/x.excalidraw.svg': '<svg/>',
  'docs/sources/example.md': _kSource,
  'docs/milestones/m.md': _kMilestone,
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

  Future<GateResult> gate([
    Map<String, String?> changes = const <String, String?>{},
  ]) async {
    for (final MapEntry<String, String?> e in <String, String?>{
      ..._kValid,
      ...changes,
    }.entries) {
      final File f = File('${dir.path}/${e.key}');
      if (e.value == null) {
        if (f.existsSync()) {
          f.deleteSync();
        }
      } else {
        f
          ..parent.createSync(recursive: true)
          ..writeAsStringSync(e.value!);
      }
    }
    return docsCheck(
      ws,
      GitRepository(ws, InfraRetry(clock: const SystemClock())),
    );
  }

  Future<List<String>> issues([
    Map<String, String?> changes = const <String, String?>{},
  ]) async {
    final GateResult r = await gate(changes);
    final List<String> list = (r.details['issues']! as List<dynamic>)
        .cast<String>();
    expect(r.ok, list.isEmpty);
    return list;
  }

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('docs_check_');
    ws = Workspace(dir.path, const IoShell(), files: const IoFileStore());
    await ws.run('git', <String>['init', '-q']);
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('a vault that follows every rule passes', () async {
    expect(await issues(), isEmpty);
  });

  test('reports unresolved, ambiguous and missing-heading links', () async {
    expect(
      await issues(<String, String?>{
        'docs/guides/b.md': '# B\n\n[[missing]] [[plan]] [[a#Nope]]\n',
      }),
      orderedEquals(<dynamic>[
        'docs/guides/b.md: [[missing]] does not resolve',
        'docs/guides/b.md: [[plan]] is ambiguous (docs/specs/t/plan.md, docs/specs/u/plan.md); qualify it with its path',
        'docs/guides/b.md: [[a#Nope]] has no heading "Nope"',
        'docs/home.md: [[b#Second heading]] has no heading "Second heading"',
      ]),
    );
  });

  test('a link to a note the host lists as external is not reported', () async {
    useProfile(const HostProfile(externalNotes: <String>{'planning'}));
    expect(
      await issues(<String, String?>{
        'docs/guides/c.md': '[[planning#Step size]] [[planning|p]] [[gone]]\n',
      }),
      <String>['docs/guides/c.md: [[gone]] does not resolve'],
    );
  });

  test('note names outside specs must be unique', () async {
    expect(
      await issues(<String, String?>{'docs/workflow/b.md': '# Another B\n'}),
      contains('duplicate note name "b": docs/guides/b.md, docs/workflow/b.md'),
    );
  });

  test('enforces where files may live', () async {
    expect(
      await issues(<String, String?>{
        'docs/stray.png': 'png',
        'docs/guides/loose.pdf': 'pdf',
        'docs/notes.md': '# Root note\n',
        'docs/misc/c.md': '# C\n',
        'docs/guides/e.base': 'views: []\n',
        'docs/guides/f.canvas': '{"nodes":[]}',
        'docs/guides/assets/y.excalidraw.md': '# Excalidraw Data\n',
        'docs/specs/t/chains/01-a/notes.md': '# Scratch\n',
      }),
      orderedEquals(<dynamic>[
        'docs/misc: unknown top-level folder (allowed: _templates, bases, guides, lessons, maps, milestones, sources, specs, workflow)',
        'docs/guides/assets/y.excalidraw.md: drawing has no exported y.excalidraw.svg beside it',
        'docs/guides/e.base: .base files belong in bases/',
        'docs/guides/f.canvas: canvases belong in maps/',
        'docs/guides/loose.pdf: attachments belong in an assets/ folder',
        'docs/notes.md: only home.md may sit at the vault root',
        'docs/specs/t/chains/01-a/notes.md: chain folders hold only CC-SS-slug.md step files',
        'docs/stray.png: attachments belong in an assets/ folder',
        'docs/stray.png: only home.md may sit at the vault root',
      ]),
    );
  });

  test('sources need their frontmatter', () async {
    expect(
      await issues(<String, String?>{
        'docs/sources/example.md': _kSource
            .replaceFirst('captured: 2026-09-29\n', '')
            .replaceFirst('kind: article', 'kind: tweet'),
      }),
      orderedEquals(<dynamic>[
        'docs/sources/example.md: frontmatter is missing "captured"',
        'docs/sources/example.md: kind "tweet" is not one of article, doc, paper, probe, video',
      ]),
    );
  });

  test('a note in milestones is allowed', () async {
    expect(
      await issues(<String, String?>{
        'docs/milestones/other.md': _kMilestone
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
        await issues(<String, String?>{
          'docs/milestones/m.md': _kMilestone
              .replaceFirst('slug: m\n', '')
              .replaceFirst('start: 2026-10-01\n', '')
              .replaceFirst('  - milestone\n', '  - other\n'),
        }),
        orderedEquals(<dynamic>[
          'docs/milestones/m.md: frontmatter is missing "slug"',
          'docs/milestones/m.md: frontmatter is missing "start"',
          'docs/milestones/m.md: tags must include "milestone"',
        ]),
      );
    },
  );

  test('canvas file nodes must exist', () async {
    expect(
      await issues(<String, String?>{
        'docs/maps/m.canvas':
            '{"nodes":[{"id":"1","type":"file","file":"guides/gone.md"}]}',
      }),
      <String>['docs/maps/m.canvas: file node "guides/gone.md" does not exist'],
    );
  });

  test('flags paths to the retired spec and agent doc folders', () async {
    expect(
      await issues(<String, String?>{
        'README.md':
            'Read $_kRetiredDocs/testing.md and $_kRetiredSpecs/x/plan.md, '
            'not docs/specs/x.\n',
      }),
      <String>[
        'README.md:1: "$_kRetiredDocs/" was retired; docs live under docs/',
        'README.md:1: "$_kRetiredSpecs/" was retired; specs live under docs/specs/',
      ],
    );
  });

  test('a spec note link path is not a retired folder', () async {
    expect(
      await issues(<String, String?>{
        'tool/x.dart': "const link = 'specs/topic/notes/foo_bar';\n",
      }),
      isEmpty,
    );
  });

  test('a missing vault is clean with no files', () async {
    final GateResult r = await docsCheck(
      ws,
      GitRepository(ws, InfraRetry(clock: const SystemClock())),
    );
    expect(r.ok, isTrue);
    expect(r.summary, 'docs vault clean (0 files)');
    expect(r.details['issues'], <String>[]);
  });

  test('a clean vault reports its file count in the summary', () async {
    final GateResult r = await gate();
    expect(r.ok, isTrue);
    expect(r.summary, 'docs vault clean (16 files)');
  });

  test('issue summary counts all issues but data keeps the first 20', () async {
    final GateResult r = await gate(<String, String?>{
      'docs/guides/b.md':
          '# B\n## Second heading\n${<String>[for (int i = 1; i <= 21; i++) '[[gone$i]]'].join('\n')}\n',
    });
    expect(r.ok, isFalse);
    expect(r.summary, '21 docs issue(s)');
    final List<dynamic> shown = r.data['issues']! as List<dynamic>;
    expect(shown, hasLength(20));
    expect(shown.last, 'docs/guides/b.md: [[gone20]] does not resolve');
    expect(r.details['issues'], hasLength(21));
  });

  test('hidden files and folders are ignored at any depth', () async {
    expect(
      await issues(<String, String?>{
        'docs/.stray.png': 'png',
        'docs/guides/.draft.png': 'png',
        'docs/guides/.cache/x.md': '[[nothing]] [[gone]]\n',
      }),
      isEmpty,
    );
  });

  test('templates may hold drawings and attachments', () async {
    expect(
      await issues(<String, String?>{
        'docs/_templates/y.excalidraw.md': '# Excalidraw Data\n',
        'docs/_templates/pic.png': 'png',
      }),
      isEmpty,
    );
  });

  test('a drawing with its exported svg beside it passes', () async {
    expect(
      await issues(<String, String?>{
        'docs/guides/assets/y.excalidraw.md': '# Excalidraw Data\n',
        'docs/guides/assets/y.excalidraw.svg': '<svg/>',
      }),
      isEmpty,
    );
  });

  test('bases and canvases at the vault root break two rules', () async {
    expect(
      await issues(<String, String?>{
        'docs/e.base': 'views: []\n',
        'docs/f.canvas': '{"nodes":[]}',
      }),
      orderedEquals(<dynamic>[
        'docs/e.base: only home.md may sit at the vault root',
        'docs/e.base: .base files belong in bases/',
        'docs/f.canvas: only home.md may sit at the vault root',
        'docs/f.canvas: canvases belong in maps/',
      ]),
    );
  });

  test('chain folders only restrict files at exactly that depth', () async {
    expect(
      await issues(<String, String?>{
        'docs/specs/t/chains/notes.md': '# Notes\n',
      }),
      isEmpty,
    );
  });

  test('a note name shared with one spec note is not a duplicate', () async {
    expect(
      await issues(<String, String?>{'docs/guides/plan.md': '# Plan\n'}),
      isEmpty,
    );
  });

  test('canvas JSON must parse', () async {
    expect(
      await issues(<String, String?>{'docs/maps/m.canvas': '{not json'}),
      <String>[
        'docs/maps/m.canvas: not valid JSON Canvas (Unexpected character)',
      ],
    );
  });

  test('canvas nodes that are not a list of file nodes are skipped', () async {
    expect(
      await issues(<String, String?>{
        'docs/maps/a.canvas': '[1,2]',
        'docs/maps/b.canvas': '{"nodes":"none"}',
        'docs/maps/c.canvas':
            '{"nodes":[{"id":"1","type":"text","text":"hi"},5]}',
      }),
      isEmpty,
    );
  });

  test('a source may use origin in place of url', () async {
    expect(
      await issues(<String, String?>{
        'docs/sources/example.md': _kSource.replaceFirst(
          'url: https://example.com',
          'origin: Talk',
        ),
      }),
      isEmpty,
    );
  });

  test('a source without url, origin or informs names each gap', () async {
    expect(
      await issues(<String, String?>{
        'docs/sources/example.md': _kSource
            .replaceFirst('url: https://example.com\n', '')
            .replaceFirst('informs:\n  - "[[a]]"\n', ''),
      }),
      orderedEquals(<dynamic>[
        'docs/sources/example.md: frontmatter needs "url" or "origin"',
        'docs/sources/example.md: frontmatter is missing "informs"',
      ]),
    );
  });

  test('a source without frontmatter fails every required field', () async {
    expect(
      await issues(<String, String?>{'docs/sources/example.md': '# Example\n'}),
      orderedEquals(<dynamic>[
        'docs/sources/example.md: frontmatter needs "url" or "origin"',
        'docs/sources/example.md: frontmatter is missing "captured"',
        'docs/sources/example.md: frontmatter is missing "kind"',
        'docs/sources/example.md: frontmatter is missing "informs"',
        'docs/sources/example.md: tags must include "source"',
      ]),
    );
  });

  test('broken frontmatter YAML is reported and stops the file', () async {
    expect(
      await issues(<String, String?>{
        'docs/milestones/m.md': '---\nslug: [unclosed\n---\n# M\n',
      }),
      <String>[
        "docs/milestones/m.md: frontmatter YAML: While parsing a flow sequence, expected ',' or ']'.",
      ],
    );
  });

  test('link anchors ignore fenced headings and normalise case', () async {
    expect(
      await issues(<String, String?>{
        'docs/guides/b.md':
            '# B\n## Second heading\n[[b#SECOND-heading]] [[c#Hidden]]\n',
        'docs/guides/c.md': '```\n# Hidden\n```\n',
      }),
      <String>['docs/guides/b.md: [[c#Hidden]] has no heading "Hidden"'],
    );
  });

  test(
    'links resolve through escaped pipes, block anchors and extensions',
    () async {
      expect(
        await issues(<String, String?>{
          'docs/guides/b.md':
              '# B\n## Second heading\n[[a\\|the a guide]] [[a#^blk]] [[a.md]] [[a.md#A]] '
              '[[guides/a#A]] [[a#x#A]]\n',
        }),
        isEmpty,
      );
    },
  );

  test('a self link checks headings in the note itself', () async {
    expect(
      await issues(<String, String?>{
        'docs/guides/b.md': '# B\n## Second heading\n[[#Nope]] [[#B]]\n',
      }),
      <String>['docs/guides/b.md: [[#Nope]] has no heading "Nope"'],
    );
  });

  test('links inside tilde fences and inline code are ignored', () async {
    expect(
      await issues(<String, String?>{
        'docs/guides/b.md':
            '# B\n## Second heading\n~~~\n[[gone]]\n~~~\n`[[gone2]]`\n',
      }),
      isEmpty,
    );
  });

  test('retired folder names need a word boundary and a slash', () async {
    expect(
      await issues(<String, String?>{
        'README.md': 'x_agent_docs/ and a/agent_docs/ and agent_docs\n',
      }),
      isEmpty,
    );
  });

  test('specs paths after a bracket or colon are not retired', () async {
    expect(
      await issues(<String, String?>{
        'tool/y.txt': 'see [specs/a/b](x) and https:specs/c/d\n',
      }),
      isEmpty,
    );
  });
}
