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

  List<String> runIn(Map<String, String> workspace, String path, String src) =>
      <String>[
        for (final LintViolation v in LintEngine(<LintRule>[
          BlocBarrelImportRule(),
        ]).run(<String, String>{path: src}, workspace: () => workspace))
          '${v.line} ${v.message}',
      ];

  test('hints the barrel in the directive uri form', () {
    expect(
      run(
        'packages/feature_a/lib/src/presentation/widgets/w.dart',
        "import '../bloc/a_bloc/states.dart';\n",
      ),
      <String>[
        '1 import `../bloc/a_bloc/barrel.dart` instead of `states.dart`',
      ],
    );
  });

  test('flags an export of a bloc part from another directory', () {
    expect(
      run(
        'packages/feature_a/lib/src/x.dart',
        "export 'package:feature_a/src/presentation/bloc/a_bloc/inputs.dart';\n",
      ),
      <String>[
        '1 import `package:feature_a/src/presentation/bloc/a_bloc/barrel.dart` instead of `inputs.dart`',
      ],
    );
  });

  test('reports each offending directive in file order', () {
    expect(
      run(
        'packages/feature_a/lib/src/x.dart',
        "import 'package:feature_a/src/presentation/bloc/a_bloc/bloc.dart';\n"
            "import 'dart:async';\n"
            "export 'package:feature_a/src/presentation/bloc/a_bloc/events.dart';\n",
      ),
      <String>[
        '1 import `package:feature_a/src/presentation/bloc/a_bloc/barrel.dart` instead of `bloc.dart`',
        '3 import `package:feature_a/src/presentation/bloc/a_bloc/barrel.dart` instead of `events.dart`',
      ],
    );
  });

  test(
    'passes dart: uris, non-member packages, part directives and barrels',
    () {
      expect(
        run(
          'packages/feature_a/lib/src/x.dart',
          "import 'dart:async';\n"
              "import 'package:other/src/presentation/bloc/a_bloc/bloc.dart';\n"
              "import 'package:feature_a/src/presentation/bloc/a_bloc/barrel.dart';\n"
              "part 'package:feature_a/src/presentation/bloc/a_bloc/states.dart';\n",
        ),
        isEmpty,
      );
    },
  );

  test('passes a part of a directory that is not a bloc directory', () {
    expect(
      run(
        'packages/feature_a/lib/src/x.dart',
        "import 'package:feature_a/src/other/states.dart';\n",
      ),
      isEmpty,
    );
  });

  test('passes parts imported from inside their own bloc directory', () {
    expect(
      run(
        '$dir/bloc.dart',
        "import 'package:feature_a/src/presentation/bloc/a_bloc/states.dart';\n",
      ),
      isEmpty,
    );
  });

  test('flags inputs.dart and cubit directories too', () {
    expect(
      run(
        'packages/feature_a/lib/src/x.dart',
        "import 'package:feature_a/src/presentation/bloc/a_bloc/inputs.dart';\n",
      ),
      hasLength(1),
    );
    expect(
      runIn(
        <String, String>{'packages/feature_a/lib/src/c/cubit.dart': ''},
        'packages/feature_a/lib/src/x.dart',
        "import 'package:feature_a/src/c/states.dart';\n",
      ),
      <String>[
        '1 import `package:feature_a/src/c/barrel.dart` instead of `states.dart`',
      ],
    );
  });

  test('takes bloc directories only from lib, and nothing when none exist', () {
    expect(
      runIn(
        <String, String>{'packages/feature_a/test/src/b/bloc.dart': ''},
        'packages/feature_a/lib/src/x.dart',
        "import 'package:feature_a/src/b/bloc.dart';\n",
      ),
      isEmpty,
    );
    expect(
      runIn(
        <String, String>{},
        'packages/feature_a/lib/src/x.dart',
        "import 'package:feature_a/src/presentation/bloc/a_bloc/bloc.dart';\n",
      ),
      isEmpty,
    );
  });
}
