import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/hidden_dependencies.dart';

void main() {
  group('hidden-dependencies', () {
    test(
      'reports direct construction of external IO and network dependencies',
      () {
        const String source = '''
class Repository {
  Repository() : client = HttpClient(), database = Database.open('app.db');
  final HttpClient client;
  final Database database;
}
''';
        final QualityContext context = QualityContext(<String, String>{
          'lib/src/repository.dart': source,
        });

        checkHiddenDependencies(context);

        expect(context.findings, hasLength(2));
        expect(
          context.findings.map((QualityFinding finding) => finding.message),
          everyElement(anyOf(contains('HttpClient'), contains('Database'))),
        );
      },
    );

    test('keeps raw clock fallback outside smriti/clock paths only', () {
      const String source =
          'void load() { DateTime.now(); DateTime.timestamp(); }';
      final QualityContext context = QualityContext(<String, String>{
        'apps/smriti/lib/load.dart': source,
        'packages/core/lib/load.dart': source,
        'lib/load.dart': source,
      });

      checkHiddenDependencies(context);

      expect(
        context.findings.map((QualityFinding f) => f.path),
        everyElement('lib/load.dart'),
      );
      expect(context.findings.map((QualityFinding f) => f.message), <String>[
        'Ambient DateTime.now',
        'Ambient DateTime.timestamp',
      ]);
    });

    test('reports service locator access and ambient mutable state', () {
      const String source = '''
void load() {
  final service = GetIt.instance<Repository>();
  GlobalState.current = service;
  print(DateTime.now());
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/services/load.dart': source,
      });

      checkHiddenDependencies(context);

      expect(context.findings.length, greaterThanOrEqualTo(3));
      expect(
        context.findings.map((QualityFinding finding) => finding.message),
        anyElement(contains('GetIt')),
      );
      expect(
        context.findings.map((QualityFinding finding) => finding.message),
        anyElement(contains('DateTime.now')),
      );
    });

    test('reports uncontrolled randomness but accepts seeded randomness', () {
      const String source = '''
int draw() => Random().nextInt(10);
int repeat() => Random(42).nextInt(10);
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/math.dart': source,
      });

      checkHiddenDependencies(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('Random'));
    });

    test(
      'does not report injected collaborators or DI and IO composition roots',
      () {
        const String source = '''
class Repository {
  Repository(this.client);
  final HttpClient client;
}
class AppComposition {
  final client = HttpClient();
}
''';
        final QualityContext context = QualityContext(<String, String>{
          'lib/src/repository.dart': source,
          'lib/di/composition_root.dart': source,
          'lib/src/io/http_adapter.dart': source,
        });

        checkHiddenDependencies(context);

        expect(context.findings, isEmpty);
      },
    );

    test('reports shorthand locator calls, prefixed IO construction, and global reads', () {
      const String source = '''
int mutableGlobal = 0;
void load() {
  final local = mutableGlobal;
  final service = sl<Repository>();
  final file = io.File('data');
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/load.dart': source,
      });

      checkHiddenDependencies(context);

      expect(context.findings, hasLength(3));
      expect(
        context.findings.map((QualityFinding finding) => finding.message),
        contains(contains('Mutable global read mutableGlobal')),
      );
      expect(
        context.findings.map((QualityFinding finding) => finding.message),
        contains(contains('Service locator lookup')),
      );
      expect(
        context.findings.map((QualityFinding finding) => finding.message),
        contains(contains('Direct construction of File')),
      );
    });

    test('reports generic GetIt singleton and get lookups', () {
      const String source = '''
void load() {
  GetIt.I<Foo>();
  GetIt.instance.get<Foo>();
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/load.dart': source,
      });

      checkHiddenDependencies(context);

      expect(context.findings, hasLength(2));
      expect(
        context.findings.map((QualityFinding finding) => finding.message),
        everyElement(contains('Service locator lookup')),
      );
    });

    test('reports mutable global reads in function expressions', () {
      const String source = '''
int counter = 0;
int read() => counter;
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/counter.dart': source,
      });

      checkHiddenDependencies(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('counter'));
    });

    test('reports direct construction alongside an injected field', () {
      const String source = '''
class Repository {
  Repository(this.client) : other = HttpClient();
  final HttpClient client;
  final HttpClient other;
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/repository.dart': source,
      });

      checkHiddenDependencies(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('HttpClient'));
    });

    test('reports nullable service locator casts', () {
      const String source = '''
void load() {
  GetIt.instance.get<Foo?>();
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/load.dart': source,
      });

      checkHiddenDependencies(context);

      expect(context.findings, hasLength(1));
      expect(
        context.findings.single.message,
        contains('Service locator lookup'),
      );
    });

    test(
      'excludes presentation UI composition but checks presentation blocs',
      () {
        const String locator = 'void load() { GetIt.instance<Foo>(); }';
        final QualityContext context = QualityContext(<String, String>{
          'lib/src/presentation/pages/home_page.dart': locator,
          'lib/src/presentation/widgets/foo.dart': locator,
          'lib/src/presentation/widgets/sl.dart': 'Foo load() => sl<Foo>();',
          'lib/app/app_bloc_widget.dart': locator,
          'lib/src/data/http_data_source.dart': locator,
          'lib/src/presentation/bloc/home_bloc.dart': locator,
        });

        checkHiddenDependencies(context);

        expect(context.findings, hasLength(1));
        expect(
          context.findings.single.path,
          'lib/src/presentation/bloc/home_bloc.dart',
        );
        expect(
          context.findings.single.message,
          contains('Service locator lookup'),
        );
      },
    );

    test('excludes adapter paths from all hidden dependency checks', () {
      const String source = '''
class HttpDataSource {
  final client = HttpClient();
  final value = DateTime.now();
  void load() { GetIt.I<SessionBloc>(); }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/data/http_data_source.dart': source,
        'lib/adapters/storage_adapter.dart': source,
      });

      checkHiddenDependencies(context);

      expect(context.findings, isEmpty);
    });

    test('exempts any bloc widget composition path from service lookup', () {
      const String source = 'void compose() { GetIt.I<SessionBloc>(); }';
      final QualityContext context = QualityContext(<String, String>{
        'lib/app/session_bloc_widget.dart': source,
        'lib/feature/profile_bloc_widget.dart': source,
        'lib/feature/profile_bloc.dart': source,
      });

      checkHiddenDependencies(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/feature/profile_bloc.dart');
    });

    test(
      'exempts actual composition classes but flags unrelated App classes',
      () {
        const String source = '''
class AppService { final client = HttpClient(); }
class AppComposition { final client = HttpClient(); }
class ServiceApp { final client = HttpClient(); }
class BootstrapModule { final client = HttpClient(); }
''';
        final QualityContext context = QualityContext(<String, String>{
          'lib/services.dart': source,
        });

        checkHiddenDependencies(context);

        expect(context.findings, hasLength(2));
        expect(
          context.findings.map((QualityFinding finding) => finding.message),
          everyElement(contains('HttpClient')),
        );
        expect(
          context.findings.map((QualityFinding finding) => finding.line),
          containsAll(<int>[1, 3]),
        );
      },
    );

    test('reports only target files', () {
      const String source = 'int draw() => Random().nextInt(10);';
      final QualityContext context = QualityContext(
        <String, String>{'lib/src/a.dart': source, 'lib/src/b.dart': source},
        targets: <String>{'lib/src/b.dart'},
      );

      checkHiddenDependencies(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/src/b.dart');
    });
    test('flags HttpClient construction in service-named data source', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/services/http_data_source_service.dart':
            'class AppService { final client = HttpClient(); }',
      });

      checkHiddenDependencies(context);

      expect(context.findings, hasLength(1));
      expect(
        context.findings.single.path,
        'lib/services/http_data_source_service.dart',
      );
      expect(context.findings.single.message, contains('HttpClient'));
    });

    test('exempts basename adapter and data-source conventions', () {
      const String source = 'class Service { final client = HttpClient(); }';
      final QualityContext context = QualityContext(<String, String>{
        'lib/adapter.dart': source,
        'lib/http_adapter.dart': source,
        'lib/data_source.dart': source,
        'lib/http_data_source.dart': source,
      });

      checkHiddenDependencies(context);

      expect(context.findings, isEmpty);
    });

    test('does not exempt adapter or data-source words embedded in other basenames', () {
      const String source = 'class Service { final client = HttpClient(); }';
      final QualityContext context = QualityContext(<String, String>{
        'lib/services/http_data_source_service.dart': source,
        'lib/services/http_adapter_service.dart': source,
        'lib/services/http_datasource.dart': source,
        'lib/services/nonadapter.dart': source,
        'lib/services/metadata_source.dart': source,
      });

      checkHiddenDependencies(context);

      expect(context.findings, hasLength(5));
      expect(
        context.findings.map((QualityFinding finding) => finding.path),
        containsAll(<String>[
          'lib/services/http_data_source_service.dart',
          'lib/services/http_adapter_service.dart',
          'lib/services/http_datasource.dart',
          'lib/services/nonadapter.dart',
          'lib/services/metadata_source.dart',
        ]),
      );
    });

    test('reports getIt lookups and asynchronous lookups', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': 'void f() { getIt<A>(); getIt.get<A>(); getIt.getAsync<A>(); sl.get<A>(); GetIt.I.getAsync<A>(); }',
      });
      checkHiddenDependencies(context);
      expect(context.findings, hasLength(5));
    });
    test('reports mutable globals used as receivers and across parts', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': "part 'b.dart'; List<int> cache = <int>[]; void f() => cache.clear();",
        'lib/b.dart': "part of 'a.dart'; int g() => cache.length;",
      });
      checkHiddenDependencies(context);
      expect(context.findings.map((QualityFinding f) => f.path), <String>[
        'lib/a.dart',
        'lib/b.dart',
      ]);
    });
    test('ignores members and shadowing bindings named like a global', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': 'int cache = 0; void f(Box box) { box.cache; box.cache(); } void g(int cache) { print(cache); } void h() { final int cache = 1; print(cache); }',
      });
      checkHiddenDependencies(context);
      expect(context.findings, isEmpty);
    });
    test('ignores non-lookup members called on service locators', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': 'void f(Object a) { sl.isRegistered<A>(); getIt.registerSingleton(a); GetIt.instance.registerSingleton(a); }',
      });
      checkHiddenDependencies(context);
      expect(context.findings, isEmpty);
    });
    test('names the locator in each service locator lookup message', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': 'void f() { sl<A>(); sl.call<A>(); sl.get<A>(); }',
      });
      checkHiddenDependencies(context);
      expect(
        context.findings.map((QualityFinding finding) => finding.message),
        <String>[
          'Service locator lookup via sl',
          'Service locator lookup via sl',
          'Service locator lookup via sl',
        ],
      );
      expect(
        context.findings.map((QualityFinding finding) => finding.line),
        <int>[1, 1, 1],
      );
    });
  });
}
