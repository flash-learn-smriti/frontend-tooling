import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';
import 'support/run_rule.dart';

const String kUiPath = 'packages/feature_x/lib/src/presentation/widgets/a.dart';

List<int> uiLines(LintRule rule, String source, {String path = kUiPath}) =>
    violationLines(rule, source, path: path);

// lint-allow: smriti/test-mirror — the hard-coded value rules share fixtures
void main() {
  setUpAll(kFixtureHost.applyLayout);
  group('isUiSource', () {
    test('covers presentation folders and design widgets only', () {
      expect(isUiSource(kUiPath), isTrue);
      expect(
        isUiSource(
          'packages/feature_auth/lib/src/verify_otp/presentation/a.dart',
        ),
        isTrue,
      );
      expect(isUiSource('packages/design/lib/src/widgets/b/c.dart'), isTrue);
      expect(
        isUiSource('packages/design/lib/src/theme/app_theme.dart'),
        isFalse,
      );
      expect(
        isUiSource('packages/core/lib/src/config/ui_config.dart'),
        isFalse,
      );
      expect(isUiSource('packages/feature_x/lib/src/data/a.dart'), isFalse);
      expect(
        isUiSource('packages/feature_x/test/presentation/a_test.dart'),
        isFalse,
      );
      expect(
        isUiSource('tool/agentctl/lib/src/plan/presentation/a.dart'),
        isFalse,
      );
    });
  });

  group('HardCodedColorRule', () {
    test('flags Color literals, fromARGB/fromRGBO and Colors.<name>', () {
      expect(
        uiLines(
          const HardCodedColorRule(),
          'final a = Color(0xFF000000);\n'
          'final b = const Color(0x00000000);\n'
          'final c = Color.fromARGB(255, 1, 2, 3);\n'
          'final d = Color.fromRGBO(1, 2, 3, 1);\n'
          'final e = Colors.white;\n'
          'final f = Colors.red.shade100;\n'
          'final g = m.Colors.black;\n',
        ),
        <int>[1, 2, 3, 4, 5, 6, 7],
      );
    });

    test('allows Colors.transparent, scheme roles and Color(variable)', () {
      expect(
        uiLines(
          const HardCodedColorRule(),
          'final a = Colors.transparent;\n'
          'final b = context.colorScheme.primary;\n'
          'final c = Color(theme.argb);\n',
        ),
        isEmpty,
      );
    });

    test('ignores files outside UI code', () {
      expect(
        uiLines(
          const HardCodedColorRule(),
          'final a = Colors.white;\n',
          path: 'packages/design/lib/src/theme/a.dart',
        ),
        isEmpty,
      );
    });
  });

  group('HardCodedTypeRule', () {
    test('flags TextStyle with arguments and literal fontSize/fontWeight', () {
      expect(
        uiLines(
          const HardCodedTypeRule(),
          'final a = TextStyle(color: c);\n'
          'final b = const TextStyle(height: 1);\n'
          'final c = s.copyWith(fontSize: 12);\n'
          'final d = s.copyWith(fontWeight: FontWeight.bold);\n',
        ),
        <int>[1, 2, 3, 4],
      );
    });

    test('allows an empty TextStyle and non-literal sizes and weights', () {
      expect(
        uiLines(
          const HardCodedTypeRule(),
          'final a = s ?? const TextStyle();\n'
          'final b = s.copyWith(fontSize: UiConfig.x, fontWeight: weight);\n',
        ),
        isEmpty,
      );
    });
  });

  group('HardCodedLayoutRule', () {
    test('flags non-zero literals in the listed calls and arguments', () {
      expect(
        uiLines(
          const HardCodedLayoutRule(),
          'final a = EdgeInsets.all(8);\n'
          'final b = const EdgeInsets.symmetric(horizontal: 4);\n'
          'final c = EdgeInsetsDirectional.only(start: -2);\n'
          'final d = BorderRadius.circular(4);\n'
          'final e = Radius.circular(2.5);\n'
          'final f = SizedBox(width: 16);\n'
          'final g = Progress(strokeWidth: 2);\n'
          'final h = Material(elevation: 4);\n'
          'final i = Duration(milliseconds: 300);\n'
          'final j = const Duration(seconds: 2);\n',
        ),
        <int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
      );
    });

    test('allows zero, constants, calendar spans and other calls', () {
      expect(
        uiLines(
          const HardCodedLayoutRule(),
          'final a = EdgeInsets.all(0);\n'
          'final b = EdgeInsets.all(UiConfig.spacingSm);\n'
          'final c = SizedBox(width: 0.0, child: x);\n'
          'final d = Duration(days: 1);\n'
          'final e = Duration(minutes: 20);\n'
          'final f = Container(width: 16);\n'
          'final g = SizedBox.square(dimension: 16);\n',
        ),
        isEmpty,
      );
    });

    test('names the literal and the call in its message', () {
      expect(
        violationMessages(
          const HardCodedLayoutRule(),
          'final a = EdgeInsets.only(left: 8);\n',
          path: kUiPath,
        ),
        <String>[
          '1 literal 8 in `EdgeInsets.only(left:)`; use a `UiConfig` constant or a purpose-named top-level const (placement: design_system#Non-negotiables)',
        ],
      );
    });

    test(
      'accepts a Duration literal in a top-level const initializer (A10)',
      () {
        expect(
          uiLines(
            const HardCodedLayoutRule(),
            'const kFade = Duration(milliseconds: 300);\n',
          ),
          isEmpty,
        );
      },
    );

    test(
      'accepts an EdgeInsets literal in a top-level const initializer (A10)',
      () {
        expect(
          uiLines(
            const HardCodedLayoutRule(),
            'const kPad = EdgeInsets.symmetric(horizontal: 4);\n',
          ),
          isEmpty,
        );
      },
    );

    test('still flags a Duration literal inside a build method (A10)', () {
      expect(
        uiLines(
          const HardCodedLayoutRule(),
          'class W {\n'
          '  Widget build(c) {\n'
          '    return Fade(d: const Duration(milliseconds: 300));\n'
          '  }\n'
          '}\n',
        ),
        <int>[3],
      );
    });

    test('still flags a Duration literal in a static const field of a widget class (A10)', () {
      expect(
        uiLines(
          const HardCodedLayoutRule(),
          'class W {\n'
          '  static const d = Duration(milliseconds: 300);\n'
          '}\n',
        ),
        <int>[2],
      );
    });

    test(
      'still flags a Duration literal in a top-level final initializer (A10)',
      () {
        expect(
          uiLines(
            const HardCodedLayoutRule(),
            'final kFade = Duration(milliseconds: 300);\n',
          ),
          <int>[1],
        );
      },
    );

    test('still flags a Duration literal in a local const (A10)', () {
      expect(
        uiLines(
          const HardCodedLayoutRule(),
          'void f() {\n'
          '  const d = Duration(milliseconds: 300);\n'
          '}\n',
        ),
        <int>[2],
      );
    });

    test('the message names a UiConfig constant or a purpose-named top-level const (A10)', () {
      expect(
        violationMessages(
          const HardCodedLayoutRule(),
          'final a = SizedBox(width: 16);\n',
          path: kUiPath,
        ).single,
        contains('`UiConfig` constant or a purpose-named top-level const'),
      );
    });
  });

  group('LiteralUiStringRule', () {
    test('flags literal and interpolated text and labels', () {
      expect(
        uiLines(
          const LiteralUiStringRule(),
          "final a = Text('Hi');\n"
          "final b = const SelectableText('x');\n"
          r"final c = Text('$n');"
          '\n'
          "final d = InputDecoration(hintText: 'a', labelText: 'b');\n"
          "final e = IconButton(tooltip: 'Go');\n"
          "final f = Icon(i, semanticLabel: 'x' 'y');\n",
        ),
        <int>[1, 2, 3, 4, 4, 5, 6],
      );
    });

    test('allows l10n getters, empty strings and other calls', () {
      expect(
        uiLines(
          const LiteralUiStringRule(),
          'final a = Text(l10n.title);\n'
          "final b = Text('');\n"
          "final c = Key('k');\n"
          "final d = Text.rich(TextSpan(text: 'x'));\n",
        ),
        isEmpty,
      );
    });
  });

  group('RawExceptionRule', () {
    test('flags throw Exception( and throw StateError( in lib', () {
      expect(
        uiLines(
          RawExceptionRule(exempt: fixtureLint.rawExceptionExempt),
          "void f() { throw Exception('x'); }\n"
          "void g() => throw StateError('y');\n"
          "final h = o ?? (throw const StateError('z'));\n",
          path: 'packages/storage/lib/src/a.dart',
        ),
        <int>[1, 2, 3],
      );
    });

    test('allows typed exceptions, rethrow and non-lib code', () {
      final RawExceptionRule r = RawExceptionRule(
        exempt: fixtureLint.rawExceptionExempt,
      );
      expect(
        uiLines(
          r,
          'void f() { throw const StorageException.readFailure(cause: 1); }\n'
          'void g() { try {} on Object { rethrow; } }\n',
          path: 'apps/smriti/lib/a.dart',
        ),
        isEmpty,
      );
      expect(r.appliesTo('packages/core/test/a_test.dart'), isFalse);
      expect(r.appliesTo('packages/test_support/lib/a.dart'), isFalse);
      expect(r.appliesTo('tool/ws_runner/lib/a.dart'), isFalse);
    });
  });

  group('NotificationBypassRule', () {
    test('flags the overlay bloc and repository create outside owners', () {
      expect(
        uiLines(
          NotificationBypassRule(config: fixtureLint.notificationBypass),
          'final a = NotificationOverlayBloc();\n'
          'final AppNotificationRepositoryInterface r = get();\n'
          'void f() { r.create(n); }\n',
        ),
        <int>[1, 3],
      );
    });

    test('allows the owning packages and files without the repository', () {
      final NotificationBypassRule r = NotificationBypassRule(
        config: fixtureLint.notificationBypass,
      );
      expect(r.appliesTo('packages/notifications/lib/src/a.dart'), isFalse);
      expect(r.appliesTo('packages/storage/lib/src/a.dart'), isFalse);
      expect(r.appliesTo('packages/feature_deck/test/a_test.dart'), isFalse);
      expect(
        uiLines(
          NotificationBypassRule(config: fixtureLint.notificationBypass),
          'void f() { repo.create(n); }\n',
        ),
        isEmpty,
      );
    });
  });

  group('uiCallee', () {
    List<String?> calleesOf(String source) {
      final List<String?> out = <String?>[];
      parseString(content: source, throwIfDiagnostics: false).unit.accept(
        CallVisitor((AstNode node, String? callee, ArgumentList args) {
          out.add(callee);
        }),
      );
      return out;
    }

    test('names an unqualified call or constructor by its function name', () {
      expect(calleesOf('final x = render(1);\n'), <String?>['render']);
      expect(calleesOf('final x = Foo(1);\n'), <String?>['Foo']);
      expect(calleesOf('final x = const Foo(1);\n'), <String?>['Foo']);
    });

    test('joins a named constructor to its type', () {
      expect(calleesOf('final x = const Foo.named(1);\n'), <String?>[
        'Foo.named',
      ]);
    });

    test('joins a type-named static call to its type', () {
      expect(calleesOf('final x = Foo.of(1);\n'), <String?>['Foo.of']);
      expect(calleesOf('final x = m.Foo.of(1);\n'), <String?>['Foo.of']);
    });

    test('drops a lowercase or private owner of a call', () {
      expect(calleesOf('final x = foo.bar(1);\n'), <String?>[null]);
      expect(calleesOf('final x = m.foo.bar(1);\n'), <String?>[null]);
      expect(calleesOf('final x = _Foo.of(1);\n'), <String?>[null]);
      expect(calleesOf("final x = 'a'.trim();\n"), <String?>[null]);
    });

    test('drops a call on a call result, and still names the inner call', () {
      expect(calleesOf('final x = get().bar(1);\n'), <String?>[null, 'get']);
    });

    test('drops the import prefix of a constructor call', () {
      expect(calleesOf('final x = const m.Foo(1);\n'), <String?>['Foo']);
    });

    test('names nothing for a node that is not a call', () {
      expect(
        uiCallee(
          parseString(
            content: 'final x = 1;\n',
            throwIfDiagnostics: false,
          ).unit,
        ),
        isNull,
      );
    });
  });
}
