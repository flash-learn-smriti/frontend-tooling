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
  });
}
