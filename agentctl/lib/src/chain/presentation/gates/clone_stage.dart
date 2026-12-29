import 'dart:convert';

import 'package:agentctl/src/chain/domain/clone_blocks.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/review/finding_fixer.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

// quality-ignore: dependency-fan-out — CloneStage needs the git diff, file store, records and fixer for one pass

const List<String> _sourceDirs = <String>['lib', 'test', 'integration_test'];

Map<String, String> _keyedByRelative(Map<String, String> byPath, String root) =>
    <String, String>{
      for (final MapEntry<String, String> e in byPath.entries)
        p.posix.joinAll(p.split(p.relative(e.key, from: root))): e.value,
    };

@LazySingleton(scope: 'run')
class CloneStage with RunAccess {
  CloneStage({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.git,
    required this.committer,
    required this.fixer,
    required this.records,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final GitRepositoryInterface git;
  final Committer committer;
  final FindingFixer fixer;
  final RunRecords records;

  Future<void> run() async {
    final String base = await committer.chainBase();
    final Either<Failure, String> diff = await git.out(<String>[
      'diff',
      '--no-renames',
      '--src-prefix=a/',
      '--dst-prefix=b/',
      '-U0',
      base,
      'HEAD',
    ]);
    await diff.fold(
      (Failure f) async => log('  (clone check skipped: $f)'),
      (String text) => _fix(_findings(addedLineNumbers(text))),
    );
  }

  List<Finding> _findings(Map<String, Set<int>> added) {
    final Set<String> packages = <String>{
      for (final String path in added.keys)
        if (_scanned(path)) ?Workspace.owningPackage(path),
    };
    return <Finding>[
      for (final String package in packages)
        for (final CloneBlock b in cloneBlocks(
          sources: _sources(package),
          added: added,
          minLines: budgets.cloneMinLines,
        ))
          _finding(b),
    ];
  }

  bool _scanned(String path) =>
      path.endsWith('.dart') &&
      !isGenerated(path) &&
      budgets.clonePackages.any(
        (String prefix) => path.startsWith('$prefix/'),
      ) &&
      inRunPackages(path);

  Map<String, String> _sources(String package) =>
      _keyedByRelative(<String, String>{
        for (final String path in _dartPaths(package))
          path: ws.files.read(path).getOrElse((_) => ''),
      }, ws.root);

  List<String> _dartPaths(String package) => <String>[
    for (final String dir in _sourceDirs)
      for (final FileEntry entry
          in ws.files
              .list(ws.abs('$package/$dir'), recursive: true)
              .getOrElse((_) => const <FileEntry>[]))
        if (entry.type == EntryType.file &&
            entry.path.endsWith('.dart') &&
            !isGenerated(entry.path))
          entry.path,
  ];

  Finding _finding(CloneBlock b) {
    final String here = '${b.file}:${b.line}';
    final String there = '${b.otherFile}:${b.otherLine}';
    return Finding(
      id: b.id,
      source: 'clone',
      challenged: true,
      data: <String, Object?>{
        'title': 'Duplicate block: $here repeats $there',
        'file': b.file,
        'line': b.line,
        'other_file': b.otherFile,
        'category': 'convention',
        'package': '',
        'body':
            '${b.lines} normalized lines at $here duplicate $there. Keep one '
            'definition and use it from both places; shared test code goes '
            'into test/support/.',
        'spec_ref': '',
      },
    );
  }

  Future<void> _fix(List<Finding> findings) async {
    if (findings.isEmpty) {
      return;
    }
    log('▶ clones  ${findings.length} duplicate block(s)');
    final List<Finding> earlier =
        records.reviewState('clone')?.findings ?? const <Finding>[];
    final Set<String> known = <String>{for (final Finding f in earlier) f.id};
    final ReviewBook book = ReviewBook(
      ReviewState(
        findings: <Finding>[
          ...earlier,
          ...findings.where((Finding f) => !known.contains(f.id)),
        ],
      ),
    );
    void save(ReviewState state) => writeAtomic(
      paths.review(tag, 'clone'),
      jsonEncode(state.toJson()),
      files: ws.files,
    );
    final Map<String, List<Finding>> groups = <String, List<Finding>>{};
    for (final Finding f in findings) {
      if (has('review-fix', review: 'clone', finding: f.id) ||
          has('review-defer', review: 'clone', finding: f.id)) {
        continue;
      }
      final String other = '${f.data['other_file'] ?? f.file}';
      final List<String> pair = <String>[f.file, other]..sort();
      groups.putIfAbsent(pair.join('\n'), () => <Finding>[]).add(f);
    }
    for (final List<Finding> group in groups.values) {
      await fixer.fixBatch('clone', group, book, save);
    }
  }
}
