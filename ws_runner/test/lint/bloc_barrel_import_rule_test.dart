import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  const String dir = 'packages/feature_a/lib/src/presentation/bloc/a_bloc';
  final Map<String, String> bloc = <String, String>{
    '$dir/bloc.dart': '',
    '$dir/barrel.dart': '',
  };
  List<String> run(String path, String src) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      BlocBarrelImportRule(),
    ]).run(<String, String>{path: src}, workspace: () => bloc))
      '${v.line} ${v.message}',
  ];

  test('flags a package import of a bloc part from another directory', () {
    expect(
      run(
        'packages/feature_a/test/src/a_test.dart',
        "import 'package:feature_a/src/presentation/bloc/a_bloc/bloc.dart';\n"
            "import 'package:feature_a/src/presentation/bloc/a_bloc/barrel.dart';\n",
      ),
      <String>[
        '1 import `package:feature_a/src/presentation/bloc/a_bloc/barrel.dart` instead of `bloc.dart`',
      ],
    );
  });

  test('flags a relative import and passes imports inside the directory', () {
    expect(
      run(
        'packages/feature_a/lib/src/presentation/widgets/w.dart',
        "import '../bloc/a_bloc/states.dart';\n",
      ),
      hasLength(1),
    );
    expect(run('$dir/barrel.dart', "export 'bloc.dart';\n"), isEmpty);
  });

  test('passes other files living in a bloc directory', () {
    expect(
      run(
        'packages/feature_a/lib/src/x.dart',
        "import 'package:feature_a/src/presentation/bloc/a_bloc/helpers.dart';\n",
      ),
      isEmpty,
    );
  });
}
