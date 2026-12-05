import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path =
      'packages/a/lib/src/presentation/bloc/deck_form_bloc/bloc.dart';
  List<String> run(String body) => violationMessages(
    BlocHandlersRule(),
    'class DeckFormBloc extends Bloc<E, S> {\n'
    '  DeckFormBloc() : super(S()) {\n$body  }\n}\n',
    path: path,
  );

  test('handlerNames puts the prefix-free name first', () {
    expect(
      handlerNames('DeckFormBloc', 'DeckFormInsertEvent'),
      containsAllInOrder(<String>['_onInsert', '_onDeckFormInsertEvent']),
    );
    expect(
      handlerNames('DeckFormBloc', 'DeckFormInsertEvent'),
      contains('_onFormInsert'),
    );
  });

  test('passes registrations named like DeckFormBloc', () {
    expect(
      run(
        '    on<DeckFormInsertEvent>(_onInsert, transformer: droppable());\n'
        '    on<DeckFormTagAddEvent>(_onDeckFormTagAdd);\n',
      ),
      isEmpty,
    );
  });

  test('flags a misnamed or inline handler', () {
    expect(
      run(
        '    on<DeckFormCancelSubmitEvent>(_onCancel);\n'
        '    on<DeckFormTagAddEvent>((DeckFormTagAddEvent e, Emitter<S> emit) {});\n',
      ),
      <String>[
        '3 on<DeckFormCancelSubmitEvent> registers `_onCancel`; name it `_onCancelSubmit`',
        '4 on<DeckFormTagAddEvent> registers an inline handler; register a method `_onTagAdd`',
      ],
    );
  });
}
