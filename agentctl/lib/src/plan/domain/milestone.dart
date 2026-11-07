import 'package:agentctl/src/core/result.dart';
import 'package:yaml/yaml.dart';

const _priorities = ['P0', 'P1', 'P2'];

class MilestoneFeature {
  const MilestoneFeature({
    required this.topic,
    required this.title,
    this.issue,
    required this.priority,
    required this.minSteps,
    required this.maxSteps,
    this.dependsOn = const [],
    required this.brief,
  });

  final String topic, title, priority, brief;
  final int? issue;
  final int minSteps, maxSteps;

  /// Topics in this note, or `#<n>` for an issue elsewhere.
  final List<String> dependsOn;
}

class MilestoneNote {
  const MilestoneNote({
    required this.path,
    required this.slug,
    required this.title,
    required this.start,
    required this.features,
  });

  final String path, slug, title;
  final DateTime start;
  final List<MilestoneFeature> features;

  /// Reads and validates a milestone note; one [GateError] lists every problem.
  static MilestoneNote parse(String path, String content) {
    final problems = <String>[];
    final match = RegExp(
      r'^---\r?\n(.*?)\r?\n---',
      dotAll: true,
    ).firstMatch(content);
    var root = const <Object?, Object?>{};
    if (match == null) {
      problems.add('missing YAML frontmatter');
    } else {
      try {
        final yaml = loadYaml(match.group(1)!);
        if (yaml is Map) {
          root = yaml;
        } else {
          problems.add('frontmatter is not a map');
        }
      } on YamlException catch (e) {
        problems.add('frontmatter YAML: ${e.message}');
      }
    }

    String text(Map<Object?, Object?> m, String key, String where) {
      final v = m[key];
      if (v == null || '$v'.trim().isEmpty) {
        problems.add('$where is missing "$key"');
        return '';
      }
      return '$v'.trim();
    }

    final tags = root['tags'];
    if (tags is! List || !tags.contains('milestone')) {
      problems.add('tags must include "milestone"');
    }
    final slug = text(root, 'slug', 'the note');
    final title = text(root, 'title', 'the note');
    DateTime? start;
    final rawStart = text(root, 'start', 'the note');
    if (rawStart.isNotEmpty) {
      start = DateTime.tryParse('${rawStart.split(' ').first}T00:00:00Z');
      if (start == null) {
        problems.add('start "$rawStart" is not a YYYY-MM-DD date');
      }
    }

    final features = <MilestoneFeature>[];
    final raw = root['features'];
    if (raw is! List || raw.isEmpty) {
      problems.add('features must be a non-empty list');
    } else {
      final seen = <String>{};
      for (var i = 0; i < raw.length; i++) {
        final f = raw[i];
        if (f is! Map) {
          problems.add('feature ${i + 1} is not a map');
          continue;
        }
        final topic = '${f['topic'] ?? ''}'.trim();
        final where = topic.isEmpty ? 'feature ${i + 1}' : 'feature $topic';
        if (topic.isEmpty) {
          problems.add('$where is missing "topic"');
        } else if (!seen.add(topic)) {
          problems.add('topics must be unique: "$topic" repeats');
        }
        final priority = text(f, 'priority', where);
        if (priority.isNotEmpty && !_priorities.contains(priority)) {
          problems.add('$where has priority "$priority", not P0 to P2');
        }
        var lo = 0, hi = 0;
        final steps = f['steps'];
        if (steps is! List ||
            steps.length != 2 ||
            steps.any((s) => s is! int) ||
            (steps[0] as int) <= 0 ||
            (steps[0] as int) > (steps[1] as int)) {
          problems.add('$where needs steps: [min, max] with 0 < min <= max');
        } else {
          lo = steps[0] as int;
          hi = steps[1] as int;
        }
        final issue = f['issue'];
        if (issue != null && issue is! int) {
          problems.add('$where has issue "$issue", not an issue number');
        }
        final deps = f['depends_on'];
        if (deps != null && deps is! List) {
          problems.add('$where has depends_on that is not a list');
        }
        features.add(
          MilestoneFeature(
            topic: topic,
            title: text(f, 'title', where),
            issue: issue is int ? issue : null,
            priority: priority,
            minSteps: lo,
            maxSteps: hi,
            dependsOn: [
              if (deps is List)
                for (final d in deps) '$d',
            ],
            brief: text(f, 'brief', where),
          ),
        );
      }
      final topics = {for (final f in features) f.topic};
      for (final f in features) {
        for (final d in f.dependsOn) {
          if (!d.startsWith('#') && !topics.contains(d)) {
            problems.add(
              'feature ${f.topic} depends on "$d", which is not in the note',
            );
          }
        }
      }
      final cycle = _findCycle(features);
      if (cycle != null) problems.add('dependency cycle: ${cycle.join(' → ')}');
    }

    if (problems.isNotEmpty) throw GateError('$path: ${problems.join('; ')}');
    return MilestoneNote(
      path: path,
      slug: slug,
      title: title,
      start: start!,
      features: features,
    );
  }
}

class ScheduledFeature {
  const ScheduledFeature(
    this.feature, {
    required this.size,
    required this.days,
    required this.start,
    required this.target,
  });

  final MilestoneFeature feature;
  final String size;
  final int days;
  final DateTime start, target;
}

/// The first dependency cycle among topic dependencies, closed on its start
/// (`[a, b, a]`); null when there is none. `#<n>` entries are ignored.
List<String>? _findCycle(List<MilestoneFeature> features) {
  final deps = {
    for (final f in features)
      f.topic: [
        for (final d in f.dependsOn)
          if (!d.startsWith('#')) d,
      ],
  };
  final done = <String>{};
  List<String>? visit(String topic, List<String> path) {
    final at = path.indexOf(topic);
    if (at >= 0) return [...path.sublist(at), topic];
    if (done.contains(topic) || !deps.containsKey(topic)) return null;
    for (final d in deps[topic]!) {
      final cycle = visit(d, [...path, topic]);
      if (cycle != null) return cycle;
    }
    done.add(topic);
    return null;
  }

  for (final f in features) {
    final cycle = visit(f.topic, const []);
    if (cycle != null) return cycle;
  }
  return null;
}

String sizeFor(int maxSteps) => maxSteps <= 5
    ? 'XS'
    : maxSteps <= 10
    ? 'S'
    : maxSteps <= 20
    ? 'M'
    : maxSteps <= 40
    ? 'L'
    : 'XL';

int daysFor(int steps, int stepsPerDay) {
  final days = (steps / stepsPerDay).ceil();
  return days < 1 ? 1 : days;
}

/// Features one after another in dependency order, ties by priority then note
/// order; each starts the day after the previous one ends.
List<ScheduledFeature> schedule(
  MilestoneNote note, {
  required int stepsPerDay,
}) {
  final pending = [...note.features];
  final placed = <String>{};
  final out = <ScheduledFeature>[];
  var day = note.start;
  while (pending.isNotEmpty) {
    final ready = [
      for (final f in pending)
        if (f.dependsOn.every((d) => d.startsWith('#') || placed.contains(d)))
          f,
    ];
    // parse rejects cycles, so a ready feature always exists.
    var next = ready.first;
    for (final f in ready) {
      if (f.priority.compareTo(next.priority) < 0) next = f;
    }
    pending.remove(next);
    placed.add(next.topic);
    final days = daysFor(next.maxSteps, stepsPerDay);
    final target = day.add(Duration(days: days - 1));
    out.add(
      ScheduledFeature(
        next,
        size: sizeFor(next.maxSteps),
        days: days,
        start: day,
        target: target,
      ),
    );
    day = target.add(const Duration(days: 1));
  }
  return out;
}
