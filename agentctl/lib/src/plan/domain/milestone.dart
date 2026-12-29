import 'package:agentctl/src/core/result.dart';
import 'package:yaml/yaml.dart';

const List<String> _priorities = <String>['P0', 'P1', 'P2'];

class MilestoneFeature {
  const MilestoneFeature({
    required this.topic,
    required this.title,
    required this.priority,
    required this.minSteps,
    required this.maxSteps,
    required this.brief,
    this.issue,
    this.dependsOn = const <String>[],
  });

  final String topic;
  final String title;
  final String priority;
  final String brief;
  final int? issue;
  final int minSteps;
  final int maxSteps;

  final List<String> dependsOn;
}

DateTime? _startDate(String raw) {
  final RegExpMatch? match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$')
      .firstMatch(raw.split(' ').first);
  if (match == null) {
    return null;
  }
  final int year = int.parse(match[1]!);
  final int month = int.parse(match[2]!);
  final int day = int.parse(match[3]!);
  final DateTime date = DateTime.utc(year, month, day);
  return date.year == year && date.month == month && date.day == day
      ? date
      : null;
}

class MilestoneNote {
  const MilestoneNote({
    required this.path,
    required this.slug,
    required this.title,
    required this.start,
    required this.features,
  });

  factory MilestoneNote.parse(String path, String content) {
    final List<String> problems = <String>[];
    final RegExpMatch? match = RegExp(
      r'^---\r?\n(.*?)\r?\n---',
      dotAll: true,
    ).firstMatch(content);
    Map<Object?, Object?> root = const <Object?, Object?>{};
    if (match == null) {
      problems.add('missing YAML frontmatter');
    } else {
      try {
        final dynamic yaml = loadYaml(match.group(1)!);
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
      final Object? v = m[key];
      if (v == null || '$v'.trim().isEmpty) {
        problems.add('$where is missing "$key"');
        return '';
      }
      return '$v'.trim();
    }

    final Object? tags = root['tags'];
    if (tags is! List || !tags.contains('milestone')) {
      problems.add('tags must include "milestone"');
    }
    final String slug = text(root, 'slug', 'the note');
    final String title = text(root, 'title', 'the note');
    DateTime? start;
    final String rawStart = text(root, 'start', 'the note');
    if (rawStart.isNotEmpty) {
      start = _startDate(rawStart);
      if (start == null) {
        problems.add('start "$rawStart" is not a YYYY-MM-DD date');
      }
    }

    final List<MilestoneFeature> features = <MilestoneFeature>[];
    final Object? raw = root['features'];
    if (raw is! List || raw.isEmpty) {
      problems.add('features must be a non-empty list');
    } else {
      final Set<String> seen = <String>{};
      for (int i = 0; i < raw.length; i++) {
        final dynamic f = raw[i];
        if (f is! Map) {
          problems.add('feature ${i + 1} is not a map');
          continue;
        }
        final String topic = '${f['topic'] ?? ''}'.trim();
        final String where = topic.isEmpty
            ? 'feature ${i + 1}'
            : 'feature $topic';
        if (topic.isEmpty) {
          problems.add('$where is missing "topic"');
        } else if (!seen.add(topic)) {
          problems.add('topics must be unique: "$topic" repeats');
        }
        final String priority = text(f, 'priority', where);
        if (priority.isNotEmpty && !_priorities.contains(priority)) {
          problems.add('$where has priority "$priority", not P0 to P2');
        }
        int lo = 0;
        int hi = 0;
        final dynamic steps = f['steps'];
        if (steps is! List ||
            steps.length != 2 ||
            steps.any((Object? s) => s is! int) ||
            (steps[0] as int) <= 0 ||
            (steps[0] as int) > (steps[1] as int)) {
          problems.add('$where needs steps: [min, max] with 0 < min <= max');
        } else {
          lo = steps[0] as int;
          hi = steps[1] as int;
        }
        final dynamic issue = f['issue'];
        if (issue != null && issue is! int) {
          problems.add('$where has issue "$issue", not an issue number');
        }
        final dynamic deps = f['depends_on'];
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
            dependsOn: <String>[
              if (deps is List)
                for (final dynamic d in deps) '$d',
            ],
            brief: text(f, 'brief', where),
          ),
        );
      }
      final Set<String> topics = <String>{
        for (final MilestoneFeature f in features) f.topic,
      };
      for (final MilestoneFeature f in features) {
        for (final String d in f.dependsOn) {
          if (!d.startsWith('#') && !topics.contains(d)) {
            problems.add(
              'feature ${f.topic} depends on "$d", which is not in the note',
            );
          }
        }
      }
      final List<String>? cycle = _findCycle(features);
      if (cycle != null) {
        problems.add('dependency cycle: ${cycle.join(' → ')}');
      }
    }

    if (problems.isNotEmpty) {
      throw GateError('$path: ${problems.join('; ')}');
    }
    return MilestoneNote(
      path: path,
      slug: slug,
      title: title,
      start: start!,
      features: features,
    );
  }

  final String path;
  final String slug;
  final String title;
  final DateTime start;
  final List<MilestoneFeature> features;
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
  final DateTime start;
  final DateTime target;
}

List<String>? _findCycle(List<MilestoneFeature> features) {
  final Map<String, List<String>> deps = <String, List<String>>{
    for (final MilestoneFeature f in features)
      f.topic: <String>[
        for (final String d in f.dependsOn)
          if (!d.startsWith('#')) d,
      ],
  };
  final Set<String> done = <String>{};
  List<String>? visit(String topic, List<String> path) {
    final int at = path.indexOf(topic);
    if (at >= 0) {
      return <String>[...path.sublist(at), topic];
    }
    if (done.contains(topic) || !deps.containsKey(topic)) {
      return null;
    }
    for (final String d in deps[topic]!) {
      final List<String>? cycle = visit(d, <String>[...path, topic]);
      if (cycle != null) {
        return cycle;
      }
    }
    done.add(topic);
    return null;
  }

  for (final MilestoneFeature f in features) {
    final List<String>? cycle = visit(f.topic, const <String>[]);
    if (cycle != null) {
      return cycle;
    }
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
  final int days = (steps / stepsPerDay).ceil();
  return days < 1 ? 1 : days;
}

List<ScheduledFeature> schedule(
  MilestoneNote note, {
  required int stepsPerDay,
}) {
  final List<MilestoneFeature> pending = <MilestoneFeature>[...note.features];
  final Set<String> placed = <String>{};
  final List<ScheduledFeature> out = <ScheduledFeature>[];
  DateTime day = note.start;
  while (pending.isNotEmpty) {
    final List<MilestoneFeature> ready = <MilestoneFeature>[
      for (final MilestoneFeature f in pending)
        if (f.dependsOn.every(
          (String d) => d.startsWith('#') || placed.contains(d),
        ))
          f,
    ];
    MilestoneFeature next = ready.first;
    for (final MilestoneFeature f in ready) {
      if (f.priority.compareTo(next.priority) < 0) {
        next = f;
      }
    }
    pending.remove(next);
    placed.add(next.topic);
    final int days = daysFor(next.maxSteps, stepsPerDay);
    final DateTime target = day.add(Duration(days: days - 1));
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
