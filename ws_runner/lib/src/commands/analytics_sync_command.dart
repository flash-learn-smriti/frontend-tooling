import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/commands/analytics_sync_plan.dart';
import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:ws_runner/src/scheduler/job.dart';
import 'package:ws_runner/src/scheduler/scheduler.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

/// ponytail: one call at a time; each `posthog-cli` run rewrites its bundled
/// `~/.posthog/api-cli/<version>/posthog-api-cli.mjs`, so concurrent runs can
/// load a half-written file and die with a SyntaxError.
const int _parallelCalls = 1;
final RegExp _notFound = RegExp('definition not found', caseSensitive: false);

/// ponytail: `posthog-cli` runs on Node, whose `fetch` hangs over IPv6 on the
/// owner's network, so every call forces IPv4.
const Map<String, String> posthogCliEnvironment = <String, String>{
  'NODE_OPTIONS':
      '--dns-result-order=ipv4first --no-network-family-autoselection',
};

/// `ws analytics-sync [--dry-run]`: pushes the catalogue's descriptions,
/// owner tags and property types to PostHog, then grows the frozen lock with
/// what was synced. A dry run prints the calls and changes nothing.
Future<int> runAnalyticsSync(
  String root, {
  required ProcessRunner runner,
  required StringSink out,
  bool dryRun = false,
  HostConfig? host,
  HostFiles files = const IoHostFiles(),
}) async {
  final HostConfig config = host ?? HostConfig.load(root, files: files);
  final AnalyticsConfig? analytics = config.analytics;
  if (analytics == null) {
    out.writeln(
      'ANALYTICS SYNC REFUSED: set `analytics:` (catalogue, frozen, app) '
      'in $hostConfigFile',
    );
    return 1;
  }
  final File lockFile = files.file(p.join(root, analytics.frozen));
  final AnalyticsSyncPlan plan = AnalyticsSyncPlan.from(
    catalogue: _readJson(files.file(p.join(root, analytics.catalogue))),
    frozen: lockFile.existsSync()
        ? _readJson(lockFile)
        : const <String, Object?>{},
  );
  if (dryRun) {
    plan.calls.forEach(out.writeln);
    out.writeln('ANALYTICS SYNC DRY RUN  (${plan.calls.length} calls)');
    return 0;
  }

  final ProcessOutput? check = await _runCatalogueCheck(
    runner: runner,
    root: root,
    config: config,
    analytics: analytics,
    lockExists: lockFile.existsSync(),
  );
  if (check != null && check.exitCode != 0) {
    out
      ..writeln(check.output)
      ..writeln(
        'ANALYTICS SYNC REFUSED: ${analytics.app}/${analytics.catalogueTest} fails; fix the '
        'catalogue or the frozen lock first',
      );
    return 1;
  }

  final _SyncTally tally = await _pushCalls(runner, root, plan);
  lockFile
    ..createSync(recursive: true)
    ..writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(plan.nextLock(syncedEvents: tally.synced))}\n',
    );

  final ProcessOutput listing = await runner.run(
    'posthog-cli',
    <String>['api', 'call', 'read-data-schema', '{"query":{"kind":"events"}}'],
    workingDirectory: root,
    environment: posthogCliEnvironment,
  );
  _writeLines(
    out,
    plan.unknownEvents(listing.output),
    header: 'Events PostHog has seen that the catalogue lacks:',
  );
  _writeLines(
    out,
    tally.unseen..sort(),
    header: 'Not seen by PostHog yet (synced and frozen once first captured):',
  );
  for (final String f in tally.failed) {
    out
      ..writeln()
      ..writeln('---------------- failed ----------------')
      ..writeln(f);
  }
  out.writeln(
    '${tally.failed.isEmpty ? 'ANALYTICS SYNC DONE' : 'ANALYTICS SYNC INCOMPLETE'}  '
    '(${plan.calls.length - tally.failed.length - tally.unseen.length}/'
    '${plan.calls.length} calls, ${tally.unseen.length} not seen yet, '
    '${tally.synced.length} events frozen)',
  );
  return tally.failed.isEmpty ? 0 : 1;
}

Future<ProcessOutput?> _runCatalogueCheck({
  required ProcessRunner runner,
  required String root,
  required HostConfig config,
  required AnalyticsConfig analytics,
  required bool lockExists,
}) async {
  if (!lockExists) {
    return null;
  }
  final bool flutter = config.sdk == HostSdk.flutter;
  return runner.run(flutter ? 'flutter' : 'dart', <String>[
    'test',
    if (flutter) '--no-pub',
    analytics.catalogueTest,
  ], workingDirectory: p.join(root, analytics.app));
}

Future<_SyncTally> _pushCalls(
  ProcessRunner runner,
  String root,
  AnalyticsSyncPlan plan,
) async {
  final Map<String, PosthogCall> byId = <String, PosthogCall>{
    for (final (int i, PosthogCall call) in plan.calls.indexed) '$i': call,
  };
  final _SyncTally tally = _SyncTally();
  await for (final JobOutcome o in Scheduler(jobs: _parallelCalls).run(<Job>[
    for (final MapEntry<String, PosthogCall> e in byId.entries)
      Job(
        id: e.key,
        run: () async {
          final ProcessOutput r = await runner.run(
            'posthog-cli',
            e.value.arguments,
            workingDirectory: root,
            environment: posthogCliEnvironment,
          );
          return JobResult(ok: r.exitCode == 0, output: r.output);
        },
      ),
  ])) {
    tally.add(byId[o.id]!, o);
  }
  return tally;
}

void _writeLines(StringSink out, List<String> lines, {required String header}) {
  if (lines.isEmpty) {
    return;
  }
  out.writeln(header);
  for (final String line in lines) {
    out.writeln('  $line');
  }
}

class _SyncTally {
  final Set<String> synced = <String>{};
  final List<String> failed = <String>[];
  final List<String> unseen = <String>[];

  void add(PosthogCall call, JobOutcome o) {
    if (o.status == JobStatus.passed) {
      if (call.event case final String event) {
        synced.add(event);
      }
    } else if (_notFound.hasMatch(o.output)) {
      unseen.add('${call.input['eventName'] ?? call.input['propertyName']}');
    } else {
      failed.add('$call\n${o.output.trim()}');
    }
  }
}

Map<String, Object?> _readJson(File file) =>
    jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
