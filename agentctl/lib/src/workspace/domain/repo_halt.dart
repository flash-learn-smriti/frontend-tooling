part of 'repo.dart';

class Halt implements Exception {
  Halt(
    this.where,
    this.reason, {
    this.details = '',
    this.step = '',
    this.infra = false,
    this.exhausted = false,
    this.overridable = false,
    this.deferrable = false,
  });

  final String where;
  final String reason;
  final String details;

  final bool infra;

  final bool exhausted;

  final bool overridable;

  final bool deferrable;

  final String step;

  @override
  String toString() => 'halted at $where: $reason';
}
