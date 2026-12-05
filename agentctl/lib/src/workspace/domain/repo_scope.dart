part of 'repo.dart';

class CommitScope {
  const CommitScope({
    required this.allowed,
    this.include,
    this.allowDeletes = true,
  });

  final bool Function(String path) allowed;

  final bool Function(Change change)? include;
  final bool allowDeletes;
}
