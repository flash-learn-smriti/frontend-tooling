import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/data/scratch_tree.dart';
import 'package:agentctl/src/gates/domain/mutation_gate.dart';
import 'package:agentctl/src/gates/domain/mutation_hunks.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/tree_copier.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;

class ScratchHunkReverter implements HunkReverter {
  ScratchHunkReverter({
    required this.root,
    required this.package,
    required this.copier,
    required this.files,
  });

  static const String _workspaceRef = '.dart_tool/pub/workspace_ref.json';
  static const Set<String> _skipped = <String>{'.dart_tool', 'build', '.git'};

  final String root;
  final String package;
  final TreeCopier copier;
  final FileStore files;

  Future<Either<Failure, ScratchTree>> tryRevert(MutationHunk hunk) async {
    final String source = p.join(root, package);
    final Either<Failure, List<FileEntry>> top = files.list(source);
    if (top.isLeft()) {
      return left(top.getLeft().toNullable()!);
    }
    final List<String> rels = _packageRels(
      top.getRight().toNullable()!,
      files.exists(p.join(source, _workspaceRef)),
    );
    final Either<Failure, String> made = files.createTemp('mutation_');
    if (made.isLeft()) {
      return left(made.getLeft().toNullable()!);
    }
    final String container = made.getRight().toNullable()!;
    final Either<Failure, ScratchTree> built = await _linkWorkspace(container)
        .fold(
          (Failure f) async => left<Failure, ScratchTree>(f),
          (_) => _build(hunk, container, rels),
        );
    if (built.isLeft()) {
      files.delete(container, recursive: true);
    }
    return built;
  }

  List<String> _packageRels(List<FileEntry> top, bool hasWorkspaceRef) =>
      <String>[
        for (final FileEntry e in top)
          if (!_skipped.contains(p.basename(e.path)))
            p.posix.join(package, p.basename(e.path)),
        if (hasWorkspaceRef) p.posix.join(package, _workspaceRef),
      ];

  Either<Failure, Unit> _linkWorkspace(String container) {
    final List<String> parts = p.split(package);
    final String group = parts.first;
    final Either<Failure, Unit> linkedRoot = _linkRootEntries(container, group);
    if (linkedRoot.isLeft()) {
      return linkedRoot;
    }
    final Either<Failure, Unit> made = files.createDir(
      p.join(container, group),
    );
    if (made.isLeft()) {
      return made;
    }
    return _linkSiblings(container, group, parts);
  }

  Either<Failure, Unit> _linkRootEntries(String container, String group) {
    final Either<Failure, List<FileEntry>> entries = files.list(root);
    if (entries.isLeft()) {
      return left(entries.getLeft().toNullable()!);
    }
    for (final FileEntry e in entries.getRight().toNullable()!) {
      final String name = p.basename(e.path);
      if (name == '.git' || name == group) {
        continue;
      }
      final Either<Failure, Unit> linked = files.link(
        e.path,
        p.join(container, name),
      );
      if (linked.isLeft()) {
        return linked;
      }
    }
    return right(unit);
  }

  Either<Failure, Unit> _linkSiblings(
    String container,
    String group,
    List<String> parts,
  ) {
    final Either<Failure, List<FileEntry>> siblings = files.list(
      p.join(root, group),
    );
    if (siblings.isLeft()) {
      return left(siblings.getLeft().toNullable()!);
    }
    for (final FileEntry e in siblings.getRight().toNullable()!) {
      final String name = p.basename(e.path);
      if (name == parts[1]) {
        continue;
      }
      final Either<Failure, Unit> linked = files.link(
        e.path,
        p.join(container, group, name),
      );
      if (linked.isLeft()) {
        return linked;
      }
    }
    return right(unit);
  }

  Future<Either<Failure, ScratchTree>> _build(
    MutationHunk hunk,
    String container,
    List<String> rels,
  ) async {
    final Either<Failure, Unit> copied = await _copyRels(rels, container);
    if (copied.isLeft()) {
      return left(copied.getLeft().toNullable()!);
    }
    final String tree = p.join(container, package);
    final String inCopy = _copyOf(hunk, tree);
    final Either<Failure, Unit> applied = _applyRevert(hunk, inCopy);
    if (applied.isLeft()) {
      return left(applied.getLeft().toNullable()!);
    }
    return hashTree(files, tree).map(
      (String hash) => FsScratchTree(
        path: tree,
        hash: hash,
        container: container,
        files: files,
      ),
    );
  }

  String _copyOf(MutationHunk hunk, String tree) => p.join(
    tree,
    p.relative(p.join(root, hunk.file), from: p.join(root, package)),
  );

  Either<Failure, Unit> _applyRevert(MutationHunk hunk, String inCopy) => files
      .read(inCopy)
      .flatMap((String text) => _revert(hunk, text, inCopy))
      .flatMap((String text) => files.write(inCopy, text).map((_) => text))
      .map((_) => unit);

  Future<Either<Failure, Unit>> _copyRels(List<String> rels, String to) async {
    if (await copier.available()) {
      return copier.copy(root, rels, to);
    }
    return _copyEach(rels, to);
  }

  Either<Failure, Unit> _copyEach(List<String> rels, String to) {
    for (final String rel in rels) {
      final Either<Failure, Unit> copied = _copyRel(rel, to);
      if (copied.isLeft()) {
        return copied;
      }
    }
    return right(unit);
  }

  Either<Failure, Unit> _copyRel(String rel, String to) {
    final String src = p.normalize(p.join(root, rel));
    if (files.type(src, followLinks: false) != EntryType.directory) {
      return files.copy(src, p.normalize(p.join(to, rel)));
    }
    final Either<Failure, List<FileEntry>> entries = files.list(
      src,
      recursive: true,
      followLinks: false,
    );
    if (entries.isLeft()) {
      return left(entries.getLeft().toNullable()!);
    }
    for (final FileEntry e in entries.getRight().toNullable()!) {
      if (e.type == EntryType.directory) {
        continue;
      }
      final Either<Failure, Unit> copied = files.copy(
        e.path,
        p.normalize(p.join(to, rel, p.relative(e.path, from: src))),
      );
      if (copied.isLeft()) {
        return copied;
      }
    }
    return right(unit);
  }

  Either<Failure, String> _revert(MutationHunk hunk, String text, String path) {
    final List<String> lines = text.split('\n');
    final int at = _indexOf(lines, hunk.added);
    if (hunk.added.isEmpty || at < 0) {
      return left(
        Failure.fileSystem(path, 'hunk ${hunk.header} added lines not found'),
      );
    }
    lines.replaceRange(at, at + hunk.added.length, hunk.removed);
    return right(lines.join('\n'));
  }

  int _indexOf(List<String> lines, List<String> block) {
    for (int i = 0; i + block.length <= lines.length; i++) {
      bool match = true;
      for (int j = 0; j < block.length; j++) {
        if (lines[i + j] != block[j]) {
          match = false;
          break;
        }
      }
      if (match) {
        return i;
      }
    }
    return -1;
  }

  @override
  Future<ScratchTree> revert(MutationHunk hunk) async {
    final Either<Failure, ScratchTree> r = await tryRevert(hunk);
    return r.fold(
      (Failure f) => throw HunkRevertException(f.message),
      (ScratchTree t) => t,
    );
  }
}
