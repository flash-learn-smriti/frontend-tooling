import 'package:test/test.dart';
import 'package:ws_runner/src/agents/widget_index.dart';

const String _kHeader = '| Directory | Widgets |';
const String _kDivider = '| --- | --- |';

Map<String, String> _design({
  String barrel = '',
  Map<String, String> widgets = const <String, String>{},
}) => <String, String>{
  'packages/design/lib/design.dart': barrel,
  for (final MapEntry<String, String> e in widgets.entries)
    'packages/design/lib/src/widgets/${e.key}': e.value,
};

void main() {
  group('widgetIndexLines', () {
    test('indexes exported widget classes by directory', () {
      final Map<String, String> files = _design(
        barrel:
            "export 'src/widgets/dynamic/app_reduce_motion.dart';\n"
            "export 'src/widgets/buttons/b.dart';\n"
            "export 'src/widgets/x.dart' hide X;\n",
        widgets: <String, String>{
          'dynamic/app_reduce_motion.dart':
              'class AppReduceMotion extends StatelessWidget {}\n',
          'buttons/b.dart':
              'class B extends StatefulWidget {}\n'
              'class BState extends State<B> {}\n'
              'class _P extends StatelessWidget {}\n'
              'enum E { one }\n',
          'x.dart': 'class X extends StatelessWidget {}\n',
        },
      );

      expect(
        widgetIndexLines(files),
        equals(<String>[
          _kHeader,
          _kDivider,
          '| `buttons/` | `B` |',
          '| `dynamic/` | `AppReduceMotion` |',
        ]),
      );
    });

    test('leaves out widgets whose file is not exported', () {
      final Map<String, String> files = _design(
        barrel: "export 'src/widgets/dynamic/app_reduce_motion.dart';\n",
        widgets: <String, String>{
          'dynamic/app_reduce_motion.dart':
              'class AppReduceMotion extends StatelessWidget {}\n',
          'x.dart': 'class X extends StatelessWidget {}\n',
        },
      );

      expect(
        widgetIndexLines(files),
        equals(<String>[
          _kHeader,
          _kDivider,
          '| `dynamic/` | `AppReduceMotion` |',
        ]),
      );
    });

    test('includes InheritedWidget, InheritedNotifier and InheritedModel', () {
      final Map<String, String> files = _design(
        barrel: "export 'src/widgets/scopes/s.dart';\n",
        widgets: <String, String>{
          'scopes/s.dart':
              'class ScopeA extends InheritedWidget {}\n'
              'class ScopeB extends InheritedNotifier<ValueNotifier<int>> {}\n'
              'class ScopeC extends InheritedModel<String> {}\n',
        },
      );

      expect(
        widgetIndexLines(files),
        equals(<String>[
          _kHeader,
          _kDivider,
          '| `scopes/` | `ScopeA`, `ScopeB`, `ScopeC` |',
        ]),
      );
    });

    test('indexes exported widgets outside widgets/ by their directory', () {
      final Map<String, String> files = <String, String>{
        'packages/design/lib/design.dart':
            "export 'src/shortcuts/app_shortcuts.dart';\n",
        'packages/design/lib/src/shortcuts/app_shortcuts.dart':
            'class AppShortcuts extends StatefulWidget {}\n',
      };

      expect(
        widgetIndexLines(files),
        equals(<String>[
          _kHeader,
          _kDivider,
          '| `shortcuts/` | `AppShortcuts` |',
        ]),
      );
    });

    test('honours a show list on the export', () {
      final Map<String, String> files = _design(
        barrel: "export 'src/widgets/dynamic/multi.dart' show A;\n",
        widgets: <String, String>{
          'dynamic/multi.dart':
              'class A extends StatelessWidget {}\n'
              'class B extends StatelessWidget {}\n',
        },
      );

      expect(
        widgetIndexLines(files),
        equals(<String>[_kHeader, _kDivider, '| `dynamic/` | `A` |']),
      );
    });
  });
}
