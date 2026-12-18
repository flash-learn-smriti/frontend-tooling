import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/commands/analytics_sync_plan.dart';
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:ws_runner/src/scheduler/job.dart';
import 'package:ws_runner/src/scheduler/scheduler.dart';

/// The committed catalogue, relative to the workspace root.
const String analyticsCataloguePath =
    'apps/smriti/test/app/analytics/analytics_catalogue.json';

/// The frozen lock, relative to the workspace root.
const String analyticsFrozenLockPath = 'tool/analytics/frozen.json';

const String _appDir = 'apps/smriti';
const String _catalogueTest =
    'test/app/analytics/analytics_catalogue_test.dart';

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
}) async {
  final File lockFile = File(p.join(root, analyticsFrozenLockPath));
  final AnalyticsSyncPlan plan = AnalyticsSyncPlan.from(
    catalogue: _readJson(File(p.join(root, analyticsCataloguePath))),
    frozen: lockFile.existsSync()
        ? _readJson(lockFile)
        : const <String, Object?>{},
  );
  if (dryRun) {
    plan.calls.forEach(out.writeln);
    out.writeln('ANALYTICS SYNC DRY RUN  (${plan.calls.length} calls)');
    return 0;
  }

  final ProcessOutput? check = lockFile.existsSync()
      ? await runner.run('flutter', <String>[
          'test',
          '--no-pub',
          _catalogueTest,
        ], workingDirectory: p.join(root, _appDir))
      : null;
  if (check != null && check.exitCode != 0) {
    out
      ..writeln(check.output)
      ..writeln(
        'ANALYTICS SYNC REFUSED: $_appDir/$_catalogueTest fails; fix the '
        'catalogue or the frozen lock first',
      );
    return 1;
  }

  final Map<String, PosthogCall> byId = <String, PosthogCall>{
    for (final (int i, PosthogCall call) in plan.calls.indexed) '$i': call,
  };
  final Set<String> synced = <String>{};
  final List<String> failed = <String>[];
  final List<String> unseen = <String>[];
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
    final PosthogCall call = byId[o.id]!;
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

  lockFile
    ..createSync(recursive: true)
    ..writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(plan.nextLock(syncedEvents: synced))}\n',
    );

  final ProcessOutput listing = await runner.run(
    'posthog-cli',
    <String>['api', 'call', 'read-data-schema', '{"query":{"kind":"events"}}'],
    workingDirectory: root,
    environment: posthogCliEnvironment,
  );
  final List<String> unknown = plan.unknownEvents(listing.output);
  if (unknown.isNotEmpty) {
    out.writeln('Events PostHog has seen that the catalogue lacks:');
    for (final String event in unknown) {
      out.writeln('  $event');
    }
  }

  if (unseen.isNotEmpty) {
    out.writeln(
      'Not seen by PostHog yet (synced and frozen once first captured):',
    );
    for (final String name in unseen..sort()) {
      out.writeln('  $name');
    }
  }
  for (final String f in failed) {
    out
      ..writeln()
      ..writeln('---------------- failed ----------------')
      ..writeln(f);
  }
  out.writeln(
    '${failed.isEmpty ? 'ANALYTICS SYNC DONE' : 'ANALYTICS SYNC INCOMPLETE'}  '
    '(${plan.calls.length - failed.length - unseen.length}/'
    '${plan.calls.length} calls, ${unseen.length} not seen yet, '
    '${synced.length} events frozen)',
  );
  return failed.isEmpty ? 0 : 1;
}

Map<String, Object?> _readJson(File file) =>
    jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
