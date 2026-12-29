part of 'repo.dart';

// quality-ignore: dependency-fan-out — RepoCommit wires the git port, templates, secret scan and ledger hooks into one commit pipeline.

class RepoCommit {
  const RepoCommit(
    this.ws, {
    required this.git,
    required this.templates,
    required this.secrets,
    this.log,
    this.record,
  });

  final Workspace ws;
  final GitRepositoryInterface git;
  final Templates templates;
  final void Function(String line)? log;
  final void Function(LedgerRow row)? record;
  final RepoSecretScan secrets;

  static final RegExp _pluginRegistrant = RegExp(
    r'(^|/)(GeneratedPluginRegistrant\.\w+|generated_plugin(s|_registrant)\.\w+)$',
  );

  static bool _revertable(String path) =>
      isGenerated(path) ||
      _pluginRegistrant.hasMatch(path) ||
      path.startsWith('${HostProfile.current.vaultDir}/bases/') ||
      path.startsWith('${HostProfile.current.vaultDir}/.obsidian/') ||
      RegExp('(^|/)coverage/').hasMatch(path);

  Future<Set<String>> _drift(List<Change> changes, CommitScope scope) async {
    final List<String> candidates = <String>[
      for (final Change c in changes)
        if (!scope.allowed(c.path) && _revertable(c.path)) c.path,
    ];
    if (candidates.isEmpty) {
      return const <String>{};
    }
    final Set<String> untracked = <String>{
      for (final Change c in await git.untracked().orThrow()) c.path,
    };
    return <String>{
      for (final String path in candidates)
        if (!untracked.contains(path)) path,
    };
  }

  Future<void> _revertDrift(Set<String> drift) async {
    await git.out(<String>['checkout', '--', ...drift]).orThrow();
    for (final String path in drift) {
      log?.call('  restored $path: out of scope, drift from a tool');
    }
    record?.call(LedgerRow.reverted(paths: drift.toList()));
  }

  Future<String> commit({
    required List<Change> pending,
    required String subject,
    required Map<String, String> trailers,
    required CommitScope scope,
    String body = '',
  }) async {
    List<Change> changes = _inScope(pending, scope);
    final Set<String> drift = await _drift(changes, scope);
    _haltOutsideScope(changes, drift, scope, trailers);
    if (drift.isNotEmpty) {
      await _revertDrift(drift);
      changes = _withoutDrift(changes, drift);
    }
    _haltOnDeletes(changes, scope, trailers);
    await secrets.haltOnSecrets(changes, '$subject\n$body', trailers);
    await _stage(changes);
    final String message = _commitMessage(subject, body, trailers);
    await git.out(<String>[
      'commit',
      '--no-verify',
      if (changes.isEmpty) '--allow-empty',
      '--cleanup=strip',
      '-m',
      message,
    ]).orThrow();
    return git.head().orThrow();
  }

  static List<Change> _inScope(List<Change> all, CommitScope scope) => <Change>[
    for (final Change c in all)
      if (scope.include == null || scope.include!(c)) c,
  ];

  static List<Change> _withoutDrift(List<Change> changes, Set<String> drift) =>
      <Change>[
        for (final Change c in changes)
          if (!drift.contains(c.path)) c,
      ];

  static void _haltOutsideScope(
    List<Change> changes,
    Set<String> drift,
    CommitScope scope,
    Map<String, String> trailers,
  ) {
    final List<String> outside = <String>[
      for (final Change c in changes)
        if (!scope.allowed(c.path) && !drift.contains(c.path)) c.toString(),
    ];
    if (outside.isNotEmpty) {
      throw _stepHalt(
        trailers,
        'changes outside the allowed scope: ${outside.take(10).join(', ')}',
      );
    }
  }

  static void _haltOnDeletes(
    List<Change> changes,
    CommitScope scope,
    Map<String, String> trailers,
  ) {
    if (scope.allowDeletes) {
      return;
    }
    final List<String> deleted = <String>[
      for (final Change c in changes)
        if (c.status == 'D') c.path,
    ];
    if (deleted.isNotEmpty) {
      throw _stepHalt(
        trailers,
        'this phase may not delete files: ${deleted.join(', ')}',
      );
    }
  }

  Future<void> _stage(List<Change> changes) async {
    final Set<String> deleted = <String>{
      for (final Change c in changes)
        if (c.status == 'D') c.path,
    };
    final Set<String> present = <String>{
      for (final Change c in changes)
        if (c.status != 'D') c.path,
    };
    if (deleted.isNotEmpty) {
      await git.out(<String>[
        'rm',
        '--cached',
        '--ignore-unmatch',
        '--quiet',
        '--',
        ...deleted,
      ]).orThrow();
    }
    if (present.isNotEmpty) {
      await git.out(<String>['add', '--all', '--', ...present]).orThrow();
    }
  }

  String _commitMessage(
    String subject,
    String body,
    Map<String, String> trailers,
  ) => Templates.fill(templates.source('commit'), <String, String>{
    'subject': subject,
    'body': body,
    'trailers': '${renderTrailers(trailers)}\n$trailer',
  }).replaceAll('_none_\n\n', '');
}

Halt _stepHalt(Map<String, String> trailers, String reason) =>
    Halt(_unitOf(trailers), reason, step: trailers['Step'] ?? '');

String _unitOf(Map<String, String> trailers) {
  for (final String key in <String>['Step', 'Phase']) {
    final String? v = trailers[key];
    if (v != null && v.isNotEmpty) {
      return v;
    }
  }
  return 'commit';
}
