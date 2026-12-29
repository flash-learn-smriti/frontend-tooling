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
    final Map<Object?, Object?> root = _frontmatter(content, problems);
    final Object? tags = root['tags'];
    if (tags is! List || !tags.contains('milestone')) {
      problems.add('tags must include "milestone"');
    }
    final String slug = _text(root, 'slug', 'the note', problems);
    final String title = _text(root, 'title', 'the note', problems);
    final DateTime? start = _noteStart(root, problems);
    final List<MilestoneFeature> features = _features(
      root['features'],
      problems,
    );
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

Map<Object?, Object?> _frontmatter(String content, List<String> problems) {
  final RegExpMatch? match = RegExp(
    r'^---\r?\n(.*?)\r?\n---',
    dotAll: true,
  ).firstMatch(content);
  if (match == null) {
    problems.add('missing YAML frontmatter');
    return const <Object?, Object?>{};
  }
  try {
    final dynamic yaml = loadYaml(match.group(1)!);
    if (yaml is Map) {
      return yaml;
    }
    problems.add('frontmatter is not a map');
  } on YamlException catch (e) {
    problems.add('frontmatter YAML: ${e.message}');
  }
  return const <Object?, Object?>{};
}

String _text(
  Map<Object?, Object?> m,
  String key,
  String where,
  List<String> problems,
) {
  final Object? v = m[key];
  if (v == null || '$v'.trim().isEmpty) {
    problems.add('$where is missing "$key"');
    return '';
  }
  return '$v'.trim();
}

DateTime? _noteStart(Map<Object?, Object?> root, List<String> problems) {
  final String raw = _text(root, 'start', 'the note', problems);
  if (raw.isEmpty) {
    return null;
  }
  final DateTime? start = _startDate(raw);
  if (start == null) {
    problems.add('start "$raw" is not a YYYY-MM-DD date');
  }
  return start;
}

List<MilestoneFeature> _features(Object? raw, List<String> problems) {
  if (raw is! List || raw.isEmpty) {
    problems.add('features must be a non-empty list');
    return <MilestoneFeature>[];
  }
  final List<MilestoneFeature> features = <MilestoneFeature>[];
  final Set<String> seen = <String>{};
  for (int i = 0; i < raw.length; i++) {
    final dynamic f = raw[i];
    if (f is! Map) {
      problems.add('feature ${i + 1} is not a map');
      continue;
    }
    features.add(_feature(f, i + 1, seen, problems));
  }
  _dependencyIssues(features, problems);
  return features;
}

MilestoneFeature _feature(
  Map<Object?, Object?> f,
  int ordinal,
  Set<String> seen,
  List<String> problems,
) {
  final String topic = '${f['topic'] ?? ''}'.trim();
  final String where = topic.isEmpty ? 'feature $ordinal' : 'feature $topic';
  _topicIssue(topic, where, seen, problems);
  final String priority = _text(f, 'priority', where, problems);
  if (priority.isNotEmpty && !_priorities.contains(priority)) {
    problems.add('$where has priority "$priority", not P0 to P2');
  }
  final ({int lo, int hi}) steps = _stepBounds(f['steps'], where, problems);
  final Object? issue = f['issue'];
  if (issue != null && issue is! int) {
    problems.add('$where has issue "$issue", not an issue number');
  }
  final Object? deps = f['depends_on'];
  if (deps != null && deps is! List) {
    problems.add('$where has depends_on that is not a list');
  }
  return MilestoneFeature(
    topic: topic,
    title: _text(f, 'title', where, problems),
    issue: issue is int ? issue : null,
    priority: priority,
    minSteps: steps.lo,
    maxSteps: steps.hi,
    dependsOn: _dependsOn(deps),
    brief: _text(f, 'brief', where, problems),
  );
}

void _topicIssue(
  String topic,
  String where,
  Set<String> seen,
  List<String> problems,
) {
  if (topic.isEmpty) {
    problems.add('$where is missing "topic"');
  } else if (!seen.add(topic)) {
    problems.add('topics must be unique: "$topic" repeats');
  }
}

({int lo, int hi}) _stepBounds(
  Object? steps,
  String where,
  List<String> problems,
) {
  if (steps is List && _validSteps(steps)) {
    return (lo: steps[0] as int, hi: steps[1] as int);
  }
  problems.add('$where needs steps: [min, max] with 0 < min <= max');
  return (lo: 0, hi: 0);
}

bool _validSteps(List<dynamic> steps) {
  if (steps.length != 2 || steps.any((Object? s) => s is! int)) {
    return false;
  }
  final int min = steps[0] as int;
  final int max = steps[1] as int;
  return min > 0 && min <= max;
}

List<String> _dependsOn(Object? deps) {
  if (deps is! List) {
    return <String>[];
  }
  return <String>[for (final dynamic d in deps) '$d'];
}

void _dependencyIssues(List<MilestoneFeature> features, List<String> problems) {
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

String sizeFor(int maxSteps) {
  if (maxSteps <= 5) {
    return 'XS';
  }
  if (maxSteps <= 10) {
    return 'S';
  }
  if (maxSteps <= 20) {
    return 'M';
  }
  if (maxSteps <= 40) {
    return 'L';
  }
  return 'XL';
}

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
