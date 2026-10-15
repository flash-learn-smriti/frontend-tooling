import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;

/// A gate's verdict. [data] is printed (keep it small — an agent relays it);
/// [details] only goes to the report file an agent can read on demand.
class GateResult {
  GateResult(
    this.gate, {
    required this.ok,
    required this.summary,
    Map<String, Object?>? data,
    Map<String, Object?>? details,
  }) : data = data ?? {},
       details = details ?? {};

  final String gate;
  final bool ok;
  final String summary;
  final Map<String, Object?> data;
  final Map<String, Object?> details;

  Map<String, Object?> toJson({String? report}) => {
    'gate': gate,
    'ok': ok,
    'summary': summary,
    'report': ?report,
    ...data,
  };
}

/// Raised for bad usage or an environment the gate can't run in (exit 2).
class GateError implements Exception {
  /// [transient]: the failure looks like a network or GitHub outage, so the
  /// same call may succeed later. Only the code that saw the raw output knows.
  GateError(this.message, {this.transient = false});

  final String message;
  final bool transient;

  @override
  String toString() => message;
}

/// Writes the full result to `.agent/runs/<topic>/<name>.json` and returns the
/// relative path.
String writeReport(
  String root,
  String topic,
  String name,
  GateResult r, {
  FileStore files = const IoFileStore(),
}) {
  final rel = p.posix.join('.agent', 'runs', topic, '$name.json');
  files
      .write(
        p.join(root, rel),
        const JsonEncoder.withIndent('  ')
            .convert({...r.toJson(), 'details': r.details}),
      )
      .orThrow();
  return rel;
}
