part of 'repo.dart';

class RepoSecretScan {
  const RepoSecretScan(this.ws, this.git, this.loadSecrets);

  final Workspace ws;
  final GitRepositoryInterface git;
  final SecretSet Function() loadSecrets;

  Future<void> haltOnSecrets(
    List<Change> changes,
    String message,
    Map<String, String> trailers,
  ) async {
    final SecretSet set = loadSecrets();
    if (set.isEmpty) {
      return;
    }
    final List<String> hits = <String>[..._messageHits(set, message)];
    final Set<String> untracked = await _untracked();
    for (final Change c in changes) {
      if (c.status == 'D') {
        continue;
      }
      hits.addAll(await _fileHits(set, c.path, untracked));
    }
    if (hits.isEmpty) {
      return;
    }
    throw Halt(
      _unitOf(trailers),
      'a secret value appears in the changes',
      details: hits.join('\n'),
      step: trailers['Step'] ?? '',
    );
  }

  Future<Set<String>> _untracked() async => <String>{
    for (final Change c in await git.untracked().orThrow()) c.path,
  };

  Future<List<String>> _fileHits(
    SecretSet set,
    String path,
    Set<String> untracked,
  ) async {
    final List<String> names = set.find(await _addedText(path, untracked));
    return names.isEmpty
        ? const <String>[]
        : <String>['$path: ${names.join(', ')}'];
  }

  static List<String> _messageHits(SecretSet set, String message) {
    final List<String> inMessage = set.find(message);
    return inMessage.isEmpty
        ? const <String>[]
        : <String>['commit message: ${inMessage.join(', ')}'];
  }

  Future<String> _addedText(String path, Set<String> untracked) async {
    final String abs = ws.abs(path);
    String whole() => ws.files.type(abs) == EntryType.file
        ? utf8.decode(ws.files.readBytes(abs).orThrow(), allowMalformed: true)
        : '';
    if (untracked.contains(path)) {
      return whole();
    }
    final ProcResult r = await ws.git(<String>[
      'diff',
      'HEAD',
      '--no-renames',
      '--no-color',
      '-U0',
      '--',
      ':(literal)$path',
    ]);
    if (!r.ok) {
      throw GateError('git diff failed: ${r.stderr}');
    }
    if (RegExp(
      r'^Binary files .* differ$',
      multiLine: true,
    ).hasMatch(r.stdout)) {
      return whole();
    }
    return <String>[
      for (final String line in const LineSplitter().convert(r.stdout))
        if (line.startsWith('+') && !line.startsWith('+++ ')) line.substring(1),
    ].join('\n');
  }
}
