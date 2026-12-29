import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const String kPath = 'packages/a/lib/src/domain/usecases/fetch_a.dart';
const String kDataPath =
    'packages/a/lib/src/data/repositories/a_repository.dart';
const String kForwardMessage =
    'A.execute only forwards to _repository.fetch; call it from the bloc or cubit and delete the use case';

void main() {
  List<String> run(String src, {String path = kPath}) =>
      violationMessages(UsecaseDepthRule(), src, path: path);

  test('flags an expression body that forwards one call', () {
    expect(
      run('''class A {
  final Repo _repository;
  A(this._repository);
  Future<Either<Failure, A>> execute(String id) => _repository.fetch(id);
}
'''),
      <String>['4 $kForwardMessage'],
    );
  });

  test('flags a block that only returns an awaited forwarded call', () {
    expect(
      run('''class A {
  final Repo _repository;
  Future<Either<Failure, A>> execute({required String id}) async {
    return await _repository.fetch(id: id);
  }
}
'''),
      <String>['3 $kForwardMessage'],
    );
  });

  test('flags a stream forwarded from a collaborator', () {
    expect(
      run('''class A {
  final Repo _repository;
  Stream<Either<Failure, List<A>>> execute() => _repository.watchAll();
}
'''),
      <String>[
        '3 A.execute only forwards to _repository.watchAll; call it from the bloc or cubit and delete the use case',
      ],
    );
  });

  test('flags a use case that only adds analytics to one call', () {
    expect(
      run('''class A {
  final Repo _repository;
  final AnalyticsInterface _analytics;
  Future<Either<Failure, A>> execute(String name) async {
    final Either<Failure, A> result = await _repository.create(name: name);
    result.match((_) {}, (_) => _analytics.track(const AEvent.created()));
    return result;
  }
}
'''),
      <String>[
        '4 A.execute only adds analytics to _repository.create; track the event in the repository and delete the use case',
      ],
    );
  });

  test(
    'flags analytics-only even with a branch inside the success closure',
    () {
      expect(
        run('''class A {
  final Repo _repository;
  final AnalyticsInterface _analytics;
  Future<Either<Failure, A>> execute(String name, bool trackSwitch) async {
    final Either<Failure, A> result = await _repository.create(name: name);
    result.match((_) {}, (_) {
      if (trackSwitch) {
        _analytics.track(const AEvent.created());
      }
    });
    return result;
  }
}
'''),
        <String>[
          '4 A.execute only adds analytics to _repository.create; track the event in the repository and delete the use case',
        ],
      );
    },
  );

  test('flags analytics-only when an if guards only the tracking', () {
    expect(
      run('''class A {
  final Repo _repository;
  final AnalyticsInterface _analytics;
  Future<Either<Failure, A>> execute(String name) async {
    final Either<Failure, A> result = await _repository.create(name: name);
    if (result.isRight()) {
      _analytics.track(const AEvent.created());
    }
    return result;
  }
}
'''),
      <String>[
        '4 A.execute only adds analytics to _repository.create; track the event in the repository and delete the use case',
      ],
    );
  });

  test('flags analytics-only when a flag guards the tracking', () {
    expect(
      run('''class A {
  final Repo _repository;
  final AnalyticsInterface _analytics;
  Future<Either<Failure, A>> execute(String name, bool track) async {
    final Either<Failure, A> result = await _repository.create(name: name);
    if (track) {
      result.match((_) {}, (_) => _analytics.track(const AEvent.created()));
    }
    return result;
  }
}
'''),
      <String>[
        '4 A.execute only adds analytics to _repository.create; track the event in the repository and delete the use case',
      ],
    );
  });

  test('flags analytics-only with an activity bus publish', () {
    expect(
      run('''class A {
  final Repo _repository;
  final AnalyticsInterface _analytics;
  Future<Either<Failure, A>> execute(String id) async {
    final Either<Failure, A> result = await _repository.remove(id);
    if (result.isRight()) {
      _analytics.track(const AEvent.removed());
      GetIt.I<ActivityBus>().publish(Activity.removed);
    }
    return result;
  }
}
'''),
      <String>[
        '4 A.execute only adds analytics to _repository.remove; track the event in the repository and delete the use case',
      ],
    );
  });

  test('passes an if that returns early before tracking', () {
    expect(
      run('''class A {
  final Repo _repository;
  final AnalyticsInterface _analytics;
  Future<Either<Failure, A>> execute(String name) async {
    final Either<Failure, A> result = await _repository.create(name: name);
    if (result.isLeft()) {
      return result;
    }
    _analytics.track(const AEvent.created());
    return result;
  }
}
'''),
      isEmpty,
    );
  });

  test('flags a forward that adds an injected clock reading', () {
    expect(
      run('''class A {
  final Repo _repository;
  final Clock _clock;
  Future<Either<Failure, A>> execute(Filter filter) =>
      _repository.count(filter: filter, now: _clock.now());
}
'''),
      <String>[
        '4 A.execute only forwards to _repository.count; call it from the bloc or cubit and delete the use case',
      ],
    );
  });

  test('passes a use case that calls two collaborators', () {
    expect(
      run('''class A {
  final Decks _decks;
  final Cards _cards;
  Future<Either<Failure, Stats>> execute(String id) async {
    final Either<Failure, List<Deck>> decks = await _decks.fetch(id);
    final int count = await _cards.count(id);
    return decks.map((l) => Stats(l.length, count));
  }
}
'''),
      isEmpty,
    );
  });

  test('passes a use case that branches on its input before calling', () {
    expect(
      run('''class A {
  final Repo _repository;
  Future<Either<Failure, List<A>>> execute(String query) async {
    if (query.trim().isEmpty) {
      return const Right(<A>[]);
    }
    return _repository.search(query);
  }
}
'''),
      isEmpty,
    );
  });

  test('passes a use case that transforms the result', () {
    expect(
      run('''class A {
  final Repo _repository;
  Future<Either<Failure, List<A>>> execute() => _repository.fetchAll().then((r) => r.map((l) => l.where((a) => a.active).toList()));
}
'''),
      isEmpty,
    );
  });

  test('passes a forward whose argument is computed', () {
    expect(
      run('''class A {
  final Repo _repository;
  Future<Either<Failure, A>> execute(String id) => _repository.fetch(id.trim());
}
'''),
      isEmpty,
    );
  });

  test('ignores private classes', () {
    expect(
      run('''class _Helper {
  final Repo _repository;
  Future<Either<Failure, A>> execute(String id) => _repository.fetch(id);
}
'''),
      isEmpty,
    );
  });

  test('checks only domain/usecases files', () {
    expect(
      run('''class A {
  final Repo _repository;
  Future<Either<Failure, A>> execute(String id) => _repository.fetch(id);
}
''', path: kDataPath),
      isEmpty,
    );
  });

  test('flags a use case that only tracks one const event', () {
    expect(
      violationMessages(
        UsecaseDepthRule(),
        'class RecordOpened {\n'
        '  const RecordOpened(this._analytics);\n'
        '  final AnalyticsInterface _analytics;\n'
        '  void execute() => _analytics.track(const AEvent.opened());\n'
        '}\n',
        path: 'packages/a/lib/src/domain/usecases/record_opened.dart',
      ),
      <String>[
        '4 RecordOpened.execute only forwards to _analytics.track; call it from the bloc or cubit and delete the use case',
      ],
    );
  });

  test('flags a forward with a literal argument', () {
    expect(
      run('''class A {
  final Repo _repository;
  Future<Either<Failure, A>> execute() => _repository.fetch(0);
}
'''),
      <String>['3 $kForwardMessage'],
    );
  });

  test('flags a forward through this.field', () {
    expect(
      run('''class A {
  final Repo _repository;
  Future<Either<Failure, A>> execute(String id) => this._repository.fetch(id);
}
'''),
      <String>['3 $kForwardMessage'],
    );
  });

  test('flags a forward whose argument is a const constructor call', () {
    expect(
      run('''class A {
  final Repo _repository;
  Future<Either<Failure, A>> execute() => _repository.fetch(const Id(1));
}
'''),
      <String>['3 $kForwardMessage'],
    );
  });

  test(
    'passes a forward whose argument is neither a parameter nor literal',
    () {
      expect(
        run('''class A {
  final Repo _repository;
  Future<Either<Failure, A>> execute(String id) => _repository.fetch(fallback);
}
'''),
        isEmpty,
      );
    },
  );

  test('passes a forward whose argument is a non-const constructor call', () {
    expect(
      run('''class A {
  final Repo _repository;
  Future<Either<Failure, A>> execute() => _repository.fetch(Id(1));
}
'''),
      isEmpty,
    );
  });

  test('passes a block body with more than one statement', () {
    expect(
      run('''class A {
  final Repo _repository;
  Future<Either<Failure, A>> execute(String id) async {
    print(id);
    return _repository.fetch(id);
  }
}
'''),
      isEmpty,
    );
  });

  test('passes a forward to a static field', () {
    expect(
      run('''class A {
  static final Repo _repository = Repo();
  Future<Either<Failure, A>> execute(String id) => _repository.fetch(id);
}
'''),
      isEmpty,
    );
  });

  test('passes analytics beside two calls to the collaborator', () {
    expect(
      run('''class A {
  final Repo _repository;
  final AnalyticsInterface _analytics;
  Future<Either<Failure, A>> execute(String name) async {
    final Either<Failure, A> result = await _repository.create(name: name);
    await _repository.log(name);
    _analytics.track(const AEvent.created());
    return result;
  }
}
'''),
      isEmpty,
    );
  });

  test('passes analytics tracked inside a loop', () {
    expect(
      run('''class A {
  final Repo _repository;
  final AnalyticsInterface _analytics;
  Future<Either<Failure, A>> execute(List<String> names) async {
    final Either<Failure, A> result = await _repository.create(name: names.first);
    for (final String n in names) {
      _analytics.track(const AEvent.created());
    }
    return result;
  }
}
'''),
      isEmpty,
    );
  });

  test('passes analytics behind an if that guards no tracking', () {
    expect(
      run('''class A {
  final Repo _repository;
  final AnalyticsInterface _analytics;
  Future<Either<Failure, A>> execute(String name) async {
    if (name.isEmpty) {
      print(name);
    }
    final Either<Failure, A> result = await _repository.create(name: name);
    _analytics.track(const AEvent.created());
    return result;
  }
}
'''),
      isEmpty,
    );
  });

  test('reports each use case class in source order', () {
    expect(
      run('''class A {
  final Repo _repository;
  Future<Either<Failure, A>> execute(String id) => _repository.fetch(id);
}
class B {
  final Repo _repository;
  Future<Either<Failure, B>> execute(String id) => _repository.load(id);
}
'''),
      <String>[
        '3 A.execute only forwards to _repository.fetch; call it from the bloc or cubit and delete the use case',
        '7 B.execute only forwards to _repository.load; call it from the bloc or cubit and delete the use case',
      ],
    );
  });
}
