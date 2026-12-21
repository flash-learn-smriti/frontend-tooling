import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  const String dir = 'packages/a/lib/src/presentation/bloc/a_bloc';
  List<String> run(Map<String, String> s) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      BlocLayoutRule(),
    ]).run(s))
      '${v.path} ${v.message}',
  ];

  test('passes a full bloc directory and a form bloc with inputs', () {
    expect(
      run(<String, String>{
        '$dir/bloc.dart': '',
        '$dir/barrel.dart': '',
        '$dir/events.dart': '',
        '$dir/states.dart': r'with _$S, FormzMixin',
        '$dir/inputs.dart': '',
      }),
      isEmpty,
    );
  });

  test('names the missing siblings of bloc.dart and cubit.dart', () {
    expect(
      run(<String, String>{
        '$dir/bloc.dart': '',
        '$dir/events.dart': '',
        'packages/a/lib/src/c_cubit/cubit.dart': '',
        'packages/a/lib/src/c_cubit/states.dart': '',
      }),
      <String>[
        'packages/a/lib/src/c_cubit/cubit.dart c_cubit/ needs `barrel.dart` beside `cubit.dart`',
        '$dir/bloc.dart a_bloc/ needs `barrel.dart`, `states.dart` beside `bloc.dart`',
      ],
    );
  });

  test('flags inputs.dart beside a state without FormzMixin', () {
    expect(
      run(<String, String>{
        '$dir/states.dart': 'class S {}',
        '$dir/inputs.dart': '',
      }),
      <Matcher>[
        startsWith(
          '$dir/inputs.dart `inputs.dart` only sits beside a form bloc',
        ),
      ],
    );
  });
}
