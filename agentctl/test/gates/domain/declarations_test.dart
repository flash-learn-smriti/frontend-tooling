import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/gates/domain/declarations.dart';
import 'package:agentctl/src/gates/domain/postcondition_checks.dart';
import 'package:test/test.dart';

void main() {
  group('declarations and stub drift', () {
    String? headerOf(String src, String name) =>
        declarationsIn(src)
            .where((Declaration d) => d.name == name)
            .firstOrNull
            ?.header;

    List<String> drift(String stubs, String red, String green) =>
        stubDriftFindings(
          stubKeys(stubs),
          headerIndex(<String, String>{'lib/a.dart': red}),
          headerIndex(<String, String>{'lib/a.dart': green}),
        );

    test('an abstract interface class header keeps its kind and modifiers', () {
      expect(
        headerOf('abstract interface class W {\n  void run();\n}\n', 'W'),
        'abstract interface class W',
      );
    });

    test('a mixin header differs from an abstract interface class header', () {
      expect(
        drift(
          'abstract interface class W {}',
          'abstract interface class W {}',
          'mixin W {}',
        ),
        equals(<String>[
          'W: declared as "abstract interface class W", now "mixin W"',
        ]),
      );
    });

    test('annotations and type parameters are part of the header', () {
      expect(
        headerOf('@freezed\nclass Out<T> with _\$Out<T> {\n}\n', 'Out'),
        r'@freezed class Out<T> with _$Out<T>',
      );
    });

    test('an unchanged header gives no drift', () {
      expect(
        drift(
          'abstract interface class W {}',
          'abstract interface class W {}',
          'abstract interface class W {}',
        ),
        isEmpty,
      );
    });

    test('a stub declared at red and missing at green is drift', () {
      expect(
        drift(
          'abstract interface class W {}',
          'abstract interface class W {}',
          'int x() => 1;',
        ),
        equals(<String>[
          'W: declared as "abstract interface class W", now "missing"',
        ]),
      );
    });

    test('adding async at green is not drift', () {
      expect(headerOf('Future<int> f() async {\n}\n', 'f'), 'Future<int> f()');
      expect(headerOf('Future<int> f() => throw 1;\n', 'f'), 'Future<int> f()');
    });

    test('a call site is not a declaration', () {
      expect(headerOf('void g() {\n  await f();\n  f();\n}\n', 'f'), isNull);
    });

    test('a return type with a space is read', () {
      expect(
        headerOf('Map<String, int> f(int a) {}\n', 'f'),
        'Map<String, int> f(int a)',
      );
    });

    test('a method stub is keyed by its class, not by a same-named method in '
        'another class', () {
      expect(
        stubDriftFindings(
          stubKeys('class B {\n  Future<void> close();\n}\n'),
          headerIndex(<String, String>{
            'lib/b.dart': 'class B {\n  Future<void> close();\n}\n',
          }),
          headerIndex(<String, String>{
            'lib/a.dart': 'class A {\n  void close() {}\n}\n',
            'lib/b.dart': 'class B {\n  Future<void> close();\n}\n',
          }),
        ),
        isEmpty,
      );
    });

    test('a method whose header changes in its own class is drift', () {
      expect(
        drift(
          'class B {\n  Future<void> close();\n}\n',
          'class B {\n  Future<void> close();\n}\n',
          'class B {\n  void close() {}\n}\n',
        ),
        equals(<String>[
          'B.close: declared as "Future<void> close()", now "void close()"',
        ]),
      );
    });

    test(
      'a multi-line formatted signature with a trailing comma is not drift',
      () {
        expect(
          drift(
            'Future<int> f(int a, int b) => throw 1;\n',
            'Future<int> f(int a, int b) => throw 1;\n',
            'Future<int> f(\n  int a,\n  int b,\n) async {\n  return 1;\n}\n',
          ),
          isEmpty,
        );
      },
    );

    test('a named parameter default is kept in the header', () {
      expect(headerOf('void f({int a = 1}) {}\n', 'f'), 'void f({int a = 1})');
    });

    test('a top-level const and getter are declarations', () {
      expect(headerOf('const kFoo = 1;\n', 'kFoo'), 'const kFoo');
      expect(headerOf('int get kBar => 2;\n', 'kBar'), 'int get kBar');
    });

    test('a function-typed field is declared under its own name', () {
      const String src =
          'class C {\n  final void Function() onTap;\n'
          '  void Function(int) onChanged;\n}\n';
      expect(declares(src, 'onTap'), isTrue);
      expect(declares(src, 'onChanged'), isTrue);
      expect(declares(src, 'Function'), isFalse);
      expect(headerOf(src, 'onTap'), 'final void Function() onTap');
      expect(headerOf(src, 'onChanged'), 'void Function(int) onChanged');
    });

    test('two function-typed fields in one class get separate keys', () {
      expect(
        stubKeys(
          'class C {\n  void Function() onTap;\n'
          '  void Function(int) onChanged;\n}\n',
        ),
        equals(<DeclKey>[(null, 'C'), ('C', 'onTap'), ('C', 'onChanged')]),
      );
    });

    test('a nullable function-typed field with nested parameters is '
        'declared', () {
      expect(
        headerOf(
          'class C {\n  void Function(void Function() cb)? onDone;\n}\n',
          'onDone',
        ),
        'void Function(void Function() cb)? onDone',
      );
    });

    test('a function-typed getter is declared under its own name', () {
      expect(
        headerOf('void Function() get cb => () {};\n', 'cb'),
        'void Function() get cb',
      );
    });

    test('a changed callback signature is drift for that field', () {
      expect(
        drift(
          'class C {\n  final void Function() onTap;\n}\n',
          'class C {\n  final void Function() onTap;\n}\n',
          'class C {\n  final void Function(int) onTap;\n}\n',
        ),
        equals(<String>[
          'C.onTap: declared as "final void Function() onTap", now "final void Function(int) onTap"',
        ]),
      );
    });

    test('a record return type is a declaration', () {
      expect(
        headerOf('(int, int) pair() => (1, 2);\n', 'pair'),
        '(int, int) pair()',
      );
    });

    test('a record inside a generic is a declared field', () {
      expect(
        declares('class C {\n  List<(int, int)> xs = [];\n}\n', 'xs'),
        isTrue,
      );
    });

    test('stubKeys returns classes and their members with the owner', () {
      expect(
        stubKeys(
          'mixin M {}\nenum E { a }\ntypedef F = void Function();\n'
          '@freezed\nabstract class C {\n  int run();\n}\n',
        ),
        equals(<DeclKey>[
          (null, 'M'),
          (null, 'E'),
          (null, 'F'),
          (null, 'C'),
          ('C', 'run'),
        ]),
      );
    });
  });

  group('declaration parser shapes from feature_deck', () {
    List<String> namesIn(String src) => <String>[
      for (final Declaration d in declarationsIn(src)) d.name,
    ];

    test(
      'continuation lines of a wrapped class header are not declarations',
      () {
        const String src =
            'class Bloc1<T> extends Base<T>\n'
            '    implements Named {\n'
            '  void run() {}\n'
            '}\n'
            'class Other<T>\n'
            '    extends Base<T> {\n'
            '  void go() {}\n'
            '}\n'
            'class Mixed\n'
            '    with Named {\n'
            '}\n'
            'mixin M2\n'
            '    on Base {\n'
            '}\n';
        expect(
          namesIn(src),
          equals(<String>['Bloc1', 'run', 'Other', 'go', 'Mixed', 'M2']),
        );
      },
    );

    test('unnamed extensions on a type get unique owners and record their '
        'members', () {
      const String src =
          'extension on String {\n'
          '  bool get isBlank => trim().isEmpty;\n'
          '  String shout() => toUpperCase();\n'
          '}\n'
          'extension<T> on List<T> {\n'
          '  T get second => this[1];\n'
          '}\n';
      final List<Declaration> ds = declarationsIn(src);
      final Declaration isBlank = ds.firstWhere(
        (Declaration d) => d.name == 'isBlank',
      );
      final Declaration shout = ds.firstWhere(
        (Declaration d) => d.name == 'shout',
      );
      final Declaration second = ds.firstWhere(
        (Declaration d) => d.name == 'second',
      );
      expect(declares(src, 'on'), isFalse);
      expect(shout.owner, isNotNull);
      expect(isBlank.owner, shout.owner);
      expect(second.owner, isNotNull);
      expect(second.owner, isNot(shout.owner));
    });

    test('operator declarations are recorded under their operator name', () {
      const String src =
          'class Money {\n'
          '  bool operator ==(Object o) => o is Money;\n'
          '  Money operator +(Money o) => this;\n'
          '}\n';
      expect(
        declarationsIn(src)
            .where((Declaration d) => d.owner == 'Money')
            .map((Declaration d) => d.name)
            .toList(),
        equals(<String>['operator ==', 'operator +']),
      );
    });

    test('every name of a multi-declarator field is declared', () {
      const String src = 'class Pair {\n  final int a,\n      b;\n}\n';
      expect(namesIn(src), equals(<String>['Pair', 'a', 'b']));
    });

    test('every name of a multi-declarator field with initializers is '
        'declared', () {
      const String src = 'class Pair {\n  final int c = 1,\n      d = 2;\n}\n';
      expect(namesIn(src), equals(<String>['Pair', 'c', 'd']));
    });

    test('a multi-line record typedef declares no members and keeps its header '
        'short', () {
      const String src =
          'typedef Pair = ({\n'
          '  int a,\n'
          '  int b,\n'
          '});\n'
          'class Next {\n'
          '  void run() {}\n'
          '}\n';
      final List<Declaration> ds = declarationsIn(src);
      expect(<String>[
        for (final Declaration d in ds) '${d.owner}.${d.name}',
      ], equals(<String>['null.Pair', 'null.Next', 'Next.run']));
      expect(
        ds.firstWhere((Declaration d) => d.name == 'Pair').header,
        'typedef Pair',
      );
      expect(
        ds.firstWhere((Declaration d) => d.name == 'Next').header,
        'class Next',
      );
      expect(declaresKey(src, ('Pair', 'a')), isFalse);
      expect(declaresKey(src, ('Pair', 'b')), isFalse);
    });

    test('a record typedef with a nested brace type declares no members', () {
      const String src =
          'typedef Opts = ({\n'
          '  Map<String, int> counts,\n'
          '  bool flag,\n'
          '});\n'
          'final int after = 1;\n';
      final List<Declaration> ds = declarationsIn(src);
      expect(<String>[
        for (final Declaration d in ds) '${d.owner}.${d.name}',
      ], equals(<String>['null.Opts', 'null.after']));
      expect(
        ds.firstWhere((Declaration d) => d.name == 'after').header,
        'final int after',
      );
    });

    test('a record typedef keeps the header of a later declaration in the '
        'same file', () {
      const String before =
          'typedef Pair = ({\n'
          '  int a,\n'
          '  int b,\n'
          '});\n'
          'class Cubit {\n'
          '  Cubit();\n'
          '}\n';
      const String after =
          'typedef Pair = ({\n'
          '  int a,\n'
          '  int b,\n'
          '});\n'
          'class Cubit {\n'
          '  Cubit(int x);\n'
          '}\n';
      final Map<DeclKey, String> was = headerIndex(<String, String>{
        'lib/a.dart': before,
      });
      final Map<DeclKey, String> now = headerIndex(<String, String>{
        'lib/a.dart': after,
      });
      expect(was[(null, 'Pair')], 'typedef Pair');
      expect(was.keys.any((DeclKey k) => k.$1 == 'Pair'), isFalse);
      expect(now[(null, 'Cubit')], 'class Cubit');
      expect(was[(null, 'Cubit')], now[(null, 'Cubit')]);
    });

    test('same-line annotations do not hide the declaration', () {
      const String src =
          '@immutable class Same {\n'
          '  @override void f() {}\n'
          "  @Deprecated('use h(x)') void g() {}\n"
          '}\n';
      expect(namesIn(src), equals(<String>['Same', 'f', 'g']));
    });

    test('a getter and a setter of the same name keep both headers', () {
      const String src =
          'class Box {\n  int get size => 1;\n  set size(int v) {}\n}\n';
      final List<Declaration> ds = declarationsIn(src)
          .where((Declaration d) => d.header.contains('size'))
          .toList();
      expect(ds, hasLength(2));
      expect(ds.map((Declaration d) => d.header).toSet(), hasLength(2));
    });

    test('literal contents blanked by maskedCode are invisible to headers', () {
      String headerOfF(String src) =>
          declarationsIn(src)
              .firstWhere((Declaration d) => d.name == 'f')
              .header;
      expect(
        headerOfF("void f({String s = 'a{b'}) {}\n"),
        equals(headerOfF("void f({String s = 'zzz'}) {}\n")),
      );
    });
  });

  group('maskedCode', () {
    test('raw string contents are blanked and a backslash does not escape '
        'the closing quote', () {
      const String src =
          "const a = r'class Fake {}';\nfinal b = r'\\';\nclass Real {}\n";
      final String out = maskedCode(src);
      expect(out.length, src.length);
      expect(out, isNot(contains('Fake')));
      expect(out, isNot(contains(String.fromCharCode(0x5c))));
      expect(out, contains('class Real {}'));
    });

    test('triple-quoted strings are blanked and their newlines are kept', () {
      const String src =
          "const s = '''\nclass Fake {}\n''';\n"
          'const t = """\nclass Fake2 {}\n""";\n'
          'class Real {}\n';
      final String out = maskedCode(src);
      expect(out.length, src.length);
      expect(out.split('\n').length, src.split('\n').length);
      expect(out, isNot(contains('Fake')));
      expect(out, contains('class Real {}'));
    });

    test('a single quote inside a triple-quoted string does not close it', () {
      const String src =
          "const u = '''it's\nclass Fake3 {}''';\nclass Real2 {}\n";
      final String out = maskedCode(src);
      expect(out, isNot(contains('Fake3')));
      expect(out, contains('class Real2 {}'));
    });

    test('a dollar-brace interpolation is blanked as part of its string', () {
      const String src =
          "final a = '\${b}';\n"
          "final c = '\${ {1: 2}.length }';\n"
          "final d = '\${\"class Fake {}\"}';\n"
          'class Real {}\n';
      final String out = maskedCode(src);
      expect(out.length, src.length);
      expect(out, startsWith('final a = '));
      expect(out, isNot(contains('Fake')));
      expect(out, contains('class Real {}'));
    });
  });

  group('enum constants', () {
    test('each constant header stops at its own comma', () {
      final Map<DeclKey, String> h = headerIndex(<String, String>{
        'lib/a.dart': 'enum E {\n  a,\n  b(1),\n  c;\n  void f() {}\n}\n',
      });
      expect(h[('E', 'a')], equals('a'));
      expect(h[('E', 'b')], equals('b(1)'));
    });

    test('adding a later constant does not drift an earlier one', () {
      expect(
        stubDriftFindings(
          const <DeclKey>[('E', 'a')],
          headerIndex(<String, String>{
            'lib/a.dart': 'enum E {\n  a,\n  b,\n}\n',
          }),
          headerIndex(<String, String>{
            'lib/a.dart': 'enum E {\n  a,\n  b,\n  c,\n}\n',
          }),
        ),
        isEmpty,
      );
    });

    test('a generic method after the constants keeps its full header', () {
      final Map<DeclKey, String> h = headerIndex(<String, String>{
        'lib/a.dart': 'enum E {\n  a;\n  Map<int, String> f() => {};\n}\n',
      });
      expect(h[('E', 'f')], equals('Map<int, String> f()'));
    });
  });

  group('declaration parser branches', () {
    String headerNamed(String src, String name) =>
        declarationsIn(src)
            .firstWhere((Declaration d) => d.name == name)
            .header;

    List<String> ownedNames(String src) => <String>[
      for (final Declaration d in declarationsIn(src)) '${d.owner}.${d.name}',
    ];

    test('a named extension is declared and owns its members', () {
      const String src =
          'extension Shout on String {\n'
          '  String shout() => toUpperCase();\n'
          '}\n';
      expect(ownedNames(src), equals(<String>['null.Shout', 'Shout.shout']));
      expect(headerNamed(src, 'Shout'), 'extension Shout on String');
      expect(headerNamed(src, 'shout'), 'String shout()');
    });

    test('a forward class declaration does not capture the next member', () {
      expect(
        ownedNames('class Fwd;\nvoid g() {}\n'),
        equals(<String>['null.Fwd', 'null.g']),
      );
    });

    test('a typedef opens no body for the members after it', () {
      expect(
        ownedNames('typedef Cb = void Function();\nvoid g() {}\n'),
        equals(<String>['null.Cb', 'null.g']),
      );
    });

    test('a local variable inside a method body is not a member', () {
      expect(
        ownedNames('class A {\n  void f() {\n    int x = 1;\n  }\n}\n'),
        equals(<String>['null.A', 'A.f']),
      );
    });

    test('a parameter that wraps onto its own line is not a member', () {
      expect(
        ownedNames('void f(int a,\n    int b) {}\n'),
        equals(<String>['null.f']),
      );
    });

    test('an extension type keeps its header and owns its members', () {
      const String src =
          'extension type Id(int v) {\n'
          '  int get raw => v;\n'
          '}\n';
      expect(ownedNames(src), equals(<String>['null.Id', 'Id.raw']));
      expect(headerNamed(src, 'Id'), 'extension type Id(int v)');
    });

    test('annotations on several lines all stay in the header', () {
      expect(
        headerNamed('@freezed\n@JsonSerializable()\nclass Two {\n}\n', 'Two'),
        '@freezed @JsonSerializable() class Two',
      );
    });

    test('an annotation on its own line stays in the method header', () {
      expect(
        headerNamed('class A {\n  @override\n  void f() {}\n}\n', 'f'),
        '@override void f()',
      );
    });

    test('an annotation with nested parentheses is skipped whole', () {
      expect(
        headerNamed('@Foo(a(b), c) class Nested {}\n', 'Nested'),
        '@Foo(a(b), c) class Nested',
      );
    });

    test('a dotted annotation name is read as one annotation', () {
      expect(
        headerNamed('@json.Foo class Dotted {}\n', 'Dotted'),
        '@json.Foo class Dotted',
      );
    });

    test('two annotations on one line both stay in the header', () {
      expect(headerNamed('@a @b class Two2 {}\n', 'Two2'), '@a @b class Two2');
    });

    test('tabs between an annotation and its declaration are skipped', () {
      expect(
        headerNamed('@freezed\t\tclass Spaced {}\n', 'Spaced'),
        '@freezed class Spaced',
      );
    });

    test('a parameter default with brackets is kept in the header', () {
      expect(
        headerNamed('void f([int a = 1]) {}\n', 'f'),
        'void f([int a = 1])',
      );
    });

    test('a comma inside an enum constant argument list does not end its '
        'header', () {
      final Map<DeclKey, String> h = headerIndex(<String, String>{
        'lib/a.dart': 'enum E {\n  a(1, 2),\n  b;\n}\n',
      });
      expect(h[('E', 'a')], 'a(1, 2)');
      expect(h[('E', 'b')], 'b');
    });

    test('the last enum constant before the closing brace is declared', () {
      expect(
        ownedNames('enum E {\n  a,\n  b\n}\n'),
        equals(<String>['null.E', 'E.a', 'E.b']),
      );
    });

    test(
      'a last enum constant without a semicolon stops at the closing brace',
      () {
        final Map<DeclKey, String> h = headerIndex(<String, String>{
          'lib/a.dart': 'enum E {\n  a,\n  b(1)\n}\nclass Next {}\n',
        });
        expect(h[('E', 'b')], 'b(1)');
        expect(h[(null, 'Next')], 'class Next');
      },
    );

    test('a multi-line annotation with arguments stays in the header', () {
      expect(
        headerNamed('@Foo(\n  a: 1,\n)\nclass C {}\n', 'C'),
        '@Foo(a: 1) class C',
      );
    });

    test('a multi-line annotation on a member stays in its header', () {
      expect(
        headerNamed(
          'class A {\n  @Foo(\n    a: 1,\n  )\n  void f() {}\n}\n',
          'f',
        ),
        '@Foo(a: 1) void f()',
      );
    });

    test('a nested multi-line annotation stays in the header', () {
      expect(
        headerNamed('@A(\n  @B(\n    1,\n  ),\n)\nclass C {}\n', 'C'),
        '@A(@B(1)) class C',
      );
    });

    test('several annotations, some multi-line, stay in the header', () {
      expect(
        headerNamed('@A()\n@B(\n  x: 1,\n)\n@C\nclass K {}\n', 'K'),
        '@A() @B(x: 1) @C class K',
      );
    });

    test('an enum with members keeps constants and annotated members', () {
      final Map<DeclKey, String> h = headerIndex(<String, String>{
        'lib/a.dart':
            'enum E {\n  a,\n  b;\n  final int x;\n  @Foo(\n    1,\n  )\n'
            '  void m() {}\n}\n',
      });
      expect(h[('E', 'b')], 'b');
      expect(h[('E', 'x')], 'final int x');
      expect(h[('E', 'm')], '@Foo(1) void m()');
    });

    test('an annotation on a parameter stays in the method header', () {
      expect(
        headerNamed(
          'class A {\n  void f(\n    @Foo(\n      1,\n    )\n    int x,\n'
              '  ) {}\n  int g() => 1;\n}\n',
          'f',
        ),
        'void f(@Foo(1) int x)',
      );
    });

    test('a top-level variable header stops at its initializer', () {
      expect(headerNamed('int topLevel = 3;\n', 'topLevel'), 'int topLevel');
    });
  });
}
