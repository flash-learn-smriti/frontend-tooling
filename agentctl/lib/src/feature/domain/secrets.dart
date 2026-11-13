import 'dart:convert';

import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;

import '../../chain/domain/ledger.dart';
import '../../core/failure.dart';
import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../github/domain/entities/github_entities.dart';
import '../../github/domain/repositories/git_hub_repository_interface.dart';
import '../../workspace/domain/file_store.dart';
import '../../workspace/domain/workspace.dart';
import 'local_env.dart' show envDir, tlsDir;

/// Env keys that hold a secret. Other keys (URLs, flags, limits) would halt
/// ordinary work, so their values are not scanned for.
final _secretKey = RegExp(
  'KEY|SECRET|TOKEN|PASSWORD|PASS|DSN|PRIVATE|CREDENTIAL',
  caseSensitive: false,
);

/// Shorter values are switches, ports and short words that occur in any text.
const minSecretLength = 12;

/// A TLS key body line is at least this long; shorter lines are PEM framing.
const _minPemLine = 40;

/// The dev secret values present in a worktree: the real `.env.dev`, the TLS
/// private keys and the credentials the orchestrator passes to agents. It
/// finds them in text verbatim only; an encoded or split value gets through.
/// A value never leaves this class: [find] returns names, [redact] a marker.
class SecretSet {
  SecretSet._(this._ws, this._environment, this._values, this._stamp);

  /// Collects the set from [ws]. [environment] is the orchestrator's own.
  factory SecretSet.load(
    Workspace ws, {
    required Map<String, String> environment,
  }) {
    final values = <(String, String)>{
      ..._envFileValues(ws),
      ..._tlsValues(ws),
      for (final e in environment.entries)
        if ((e.key.startsWith('ANTHROPIC_') || e.key.startsWith('CLAUDE_')) &&
            _secretKey.hasMatch(e.key) &&
            e.value.length >= minSecretLength)
          (e.key, e.value),
    };
    return SecretSet._(
      ws,
      environment,
      // Longest first, so a value that contains another is redacted whole.
      values.toList()..sort((a, b) => b.$2.length.compareTo(a.$2.length)),
      _envStamp(ws),
    );
  }

  final Workspace _ws;
  final Map<String, String> _environment;
  final List<(String, String)> _values;
  final String? _stamp;

  bool get isEmpty => _values.isEmpty;

  /// This set, or a fresh load when `.env.dev` changed since.
  SecretSet refreshed() => _envStamp(_ws) == _stamp
      ? this
      : SecretSet.load(_ws, environment: _environment);

  /// The names (env key, TLS file or variable) whose value occurs in [text],
  /// sorted.
  List<String> find(String text) => {
    for (final (name, value) in _values)
      if (text.contains(value)) name,
  }.toList()..sort();

  /// [text] with each value replaced by `[redacted:<name>]`.
  String redact(String text) {
    var out = text;
    for (final (name, value) in _values) {
      out = out.replaceAll(value, '[redacted:$name]');
    }
    return out;
  }
}

String get _envPath => '$envDir/.env.dev';

String? _envStamp(Workspace ws) {
  final stat = ws.files.stat(ws.abs(_envPath));
  return stat.type == EntryType.notFound
      ? null
      : '${stat.modified.microsecondsSinceEpoch}:${stat.size}';
}

String _readText(FileStore files, String path) => files
    .readBytes(path)
    .fold(
      // Fail closed: an unreadable file must not silently empty the set.
      (f) => throw GateError(
        'cannot read $path for the secret scan: '
        '${f is FileSystemFailure ? f.reason : f.message}',
      ),
      (bytes) => utf8.decode(bytes, allowMalformed: true),
    );

Map<String, String> _parseEnv(String text) {
  final out = <String, String>{};
  for (final line in const LineSplitter().convert(text)) {
    final m = RegExp(r'^\s*(?:export\s+)?([A-Za-z0-9_]+)\s*=\s*(.*?)\s*$')
        .firstMatch(line);
    if (m == null) continue;
    var value = m[2]!;
    final quoted = RegExp(r'''^(["'])(.*)\1$''').firstMatch(value);
    value = quoted != null
        ? quoted[2]!
        : value.replaceFirst(RegExp(r'\s+#.*$'), '');
    out[m[1]!] = value;
  }
  return out;
}

Iterable<(String, String)> _envFileValues(Workspace ws) sync* {
  final file = ws.abs(_envPath);
  if (!ws.files.exists(file)) return;
  final example = ws.abs('$envDir/.env.example');
  final shipped = ws.files.exists(example)
      ? _parseEnv(_readText(ws.files, example))
      : const <String, String>{};
  for (final e in _parseEnv(_readText(ws.files, file)).entries) {
    if (_secretKey.hasMatch(e.key) &&
        e.value.length >= minSecretLength &&
        e.value != shipped[e.key]) {
      yield (e.key, e.value);
    }
  }
}

Iterable<(String, String)> _tlsValues(Workspace ws) sync* {
  final dir = ws.abs(tlsDir);
  if (!ws.files.exists(dir)) return;
  final entries = ws.files
      .list(dir, recursive: true, followLinks: false)
      .orThrow();
  for (final e in entries) {
    if (e.type != EntryType.file) continue;
    final text = _readText(ws.files, e.path);
    if (!text.contains('PRIVATE KEY')) continue;
    final name = p.relative(e.path, from: dir);
    for (final line in const LineSplitter().convert(text)) {
      final body = line.trim();
      if (body.length >= _minPemLine &&
          RegExp(r'^[A-Za-z0-9+/=]+$').hasMatch(body)) {
        yield (name, body);
      }
    }
  }
}

/// A [GitHubRepositoryInterface] that redacts every dev secret from the text
/// it sends, and records each redaction in the ledger (names, never values).
/// Reads and writes without free text pass through.
class RedactingGitHub implements GitHubRepositoryInterface {
  RedactingGitHub(this._inner, this._secrets, this._ledger);

  final GitHubRepositoryInterface _inner;
  final Ledger _ledger;
  SecretSet _secrets;

  Future<Either<Failure, T>> _send<T>(
    String where,
    Future<Either<Failure, T>> Function(String Function(String text) clean)
    send,
  ) async {
    _secrets = _secrets.refreshed();
    final names = <String>{};
    String clean(String text) {
      names.addAll(_secrets.find(text));
      return _secrets.redact(text);
    }

    try {
      return await send(clean);
    } finally {
      if (names.isNotEmpty) {
        _ledger.record(LedgerRow.redacted(where: where, names: names.toList()));
      }
    }
  }

  @override
  Future<Either<Failure, PullRequest>> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  }) => _send(
    'createPr',
    (c) => _inner.createPr(
      head: head,
      base: base,
      title: c(title),
      body: c(body),
      draft: draft,
    ),
  );

  @override
  Future<Either<Failure, Unit>> editPr(
    int number, {
    String? body,
    List<String> addLabels = const [],
    List<String> removeLabels = const [],
    String? base,
  }) => _send(
    'editPr',
    (c) => _inner.editPr(
      number,
      body: body == null ? null : c(body),
      addLabels: addLabels,
      removeLabels: removeLabels,
      base: base,
    ),
  );

  @override
  Future<Either<Failure, Unit>> commentPr(int number, String body) =>
      _send('commentPr', (c) => _inner.commentPr(number, c(body)));

  @override
  Future<Either<Failure, Unit>> commentIssue(int number, String body) =>
      _send('commentIssue', (c) => _inner.commentIssue(number, c(body)));

  @override
  Future<Either<Failure, Unit>> review(
    int number,
    String body,
    List<ReviewComment> comments,
  ) => _send(
    'review',
    (c) => _inner.review(number, c(body), [
      for (final r in comments) ReviewComment(r.path, r.line, c(r.body)),
    ]),
  );

  @override
  Future<Either<Failure, List<String>>> reviewComments(int number) =>
      _inner.reviewComments(number);

  @override
  Future<Either<Failure, Unit>> replyToFinding(
    int number,
    String id,
    String body,
  ) => _send(
    'replyToFinding',
    (c) => _inner.replyToFinding(number, id, c(body)),
  );

  @override
  Future<Either<Failure, Issue>> createIssue({
    required String title,
    required String body,
    List<String> labels = const [],
    bool assignMe = false,
  }) => _send(
    'createIssue',
    (c) => _inner.createIssue(
      title: c(title),
      body: c(body),
      labels: labels,
      assignMe: assignMe,
    ),
  );

  @override
  Future<Either<Failure, Unit>> editIssue(int number, {required String body}) =>
      _send('editIssue', (c) => _inner.editIssue(number, body: c(body)));

  @override
  Future<Either<Failure, Unit>> closeIssue(int number, {String? comment}) =>
      _send(
        'closeIssue',
        (c) => _inner.closeIssue(
          number,
          comment: comment == null ? null : c(comment),
        ),
      );

  @override
  Future<Either<Failure, Milestone>> createMilestone(
    String title, {
    String description = '',
    DateTime? dueOn,
  }) => _send(
    'createMilestone',
    (c) => _inner.createMilestone(
      c(title),
      description: c(description),
      dueOn: dueOn,
    ),
  );

  @override
  Future<Either<Failure, Unit>> updateMilestone(
    int number, {
    String? description,
    DateTime? dueOn,
  }) => _send(
    'updateMilestone',
    (c) => _inner.updateMilestone(
      number,
      description: description == null ? null : c(description),
      dueOn: dueOn,
    ),
  );

  @override
  Future<Either<Failure, PullRequest?>> findPr({
    required String head,
    String? base,
  }) => _inner.findPr(head: head, base: base);

  @override
  Future<Either<Failure, Map<String, PullRequest>>> findPrs({
    required String headPrefix,
  }) => _inner.findPrs(headPrefix: headPrefix);

  @override
  Future<Either<Failure, Unit>> markReady(int number) =>
      _inner.markReady(number);

  @override
  Future<Either<Failure, String>> defaultBranch() => _inner.defaultBranch();

  @override
  Future<Either<Failure, Issue?>> findIssue(String titlePrefix) =>
      _inner.findIssue(titlePrefix);

  @override
  Future<Either<Failure, Issue>> issue(int number) => _inner.issue(number);

  @override
  Future<Either<Failure, Milestone?>> findMilestone(String title) =>
      _inner.findMilestone(title);

  @override
  Future<Either<Failure, List<Issue>>> milestoneIssues(String title) =>
      _inner.milestoneIssues(title);

  @override
  Future<Either<Failure, Unit>> closeMilestone(int number) =>
      _inner.closeMilestone(number);

  @override
  Future<Either<Failure, Unit>> setMilestone(int issueOrPr, int milestone) =>
      _inner.setMilestone(issueOrPr, milestone);

  @override
  Future<Either<Failure, List<Issue>>> blockedBy(int issue) =>
      _inner.blockedBy(issue);

  @override
  Future<Either<Failure, Unit>> addBlockedBy(int issue, int blocker) =>
      _inner.addBlockedBy(issue, blocker);

  @override
  Future<Either<Failure, Unit>> addSubIssue(int parent, int child) =>
      _inner.addSubIssue(parent, child);

  @override
  Future<Either<Failure, Unit>> ensureLabel(
    String name,
    String color,
    String description,
  ) => _inner.ensureLabel(name, color, description);
}
