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

  test('handlerNames lists every accepted name in order', () {
    expect(handlerNames('DeckFormBloc', 'DeckFormInsertEvent'), <String>[
      '_onInsert',
      '_onDeckFormInsertEvent',
      '_onDeckFormInsert',
      '_onFormInsert',
      '_onInsert',
    ]);
  });

  test('handlerNames keeps the event name when it lacks the bloc prefix', () {
    expect(handlerNames('DeckFormBloc', 'InsertEvent').first, '_onInsert');
    expect(handlerNames('XBloc', 'xevent'), <String>['_onxevent', '_onxevent']);
  });

  test('handlerNames drops the prefix only when a name remains', () {
    expect(handlerNames('DeckFormBloc', 'DeckFormEvent').first, '_onDeckForm');
    expect(handlerNames('DeckFormBloc', 'DeckFormInsert').first, '_onInsert');
  });

  test('accepts the event-suffixed, prefix-free and trailing-word names', () {
    expect(
      run(
        '    on<DeckFormInsertEvent>(_onDeckFormInsertEvent);\n'
        '    on<DeckFormInsertEvent>(_onFormInsert);\n'
        '    on<DeckFormInsertEvent>(_onInsert);\n'
        '    on<DeckFormTagAddEvent>(_onAdd);\n'
        '    on<DeckFormTagAddEvent>(_onTagAdd);\n'
        '    on<DeckFormInsert>(_onInsert);\n',
      ),
      isEmpty,
    );
  });

  test('accepts a this-prefixed handler by its method name', () {
    expect(run('    on<DeckFormTagAddEvent>(this._onTagAdd);\n'), isEmpty);
  });

  test('names a misnamed this-prefixed handler by its method name', () {
    expect(
      run('    on<DeckFormCancelSubmitEvent>(this._onCancel);\n'),
      <String>[
        '3 on<DeckFormCancelSubmitEvent> registers `_onCancel`; name it `_onCancelSubmit`',
      ],
    );
  });

  test('names a handler before a named transformer by its method name', () {
    expect(
      run(
        '    on<DeckFormCancelSubmitEvent>(this._onCancel, transformer: droppable());\n'
        '    on<InsertEvent>(_onX, transformer: droppable());\n'
        '    on<InsertEvent>(transformer: droppable(), _onX);\n',
      ),
      <String>[
        '3 on<DeckFormCancelSubmitEvent> registers `_onCancel`; name it `_onCancelSubmit`',
        '4 on<InsertEvent> registers `_onX`; name it `_onInsert`',
        '5 on<InsertEvent> registers `_onX`; name it `_onInsert`',
      ],
    );
  });

  test('names an event without the bloc prefix by its bare name', () {
    expect(run('    on<InsertEvent>(_onX);\n'), <String>[
      '3 on<InsertEvent> registers `_onX`; name it `_onInsert`',
    ]);
  });

  test('names an event equal to the bloc prefix as _onDeckForm', () {
    expect(run('    on<DeckFormEvent>(_onX);\n'), <String>[
      '3 on<DeckFormEvent> registers `_onX`; name it `_onDeckForm`',
    ]);
  });

  test('reports across constructors in source order', () {
    expect(
      violationMessages(
        BlocHandlersRule(),
        'class DeckFormBloc extends Bloc<E, S> {\n'
        '  DeckFormBloc() : super(S()) {\n'
        '    on<InsertEvent>(_onX);\n'
        '  }\n'
        '  DeckFormBloc.named() : super(S()) {\n'
        '    on<CancelEvent>((e, emit) {});\n'
        '  }\n'
        '}\n',
        path: path,
      ),
      <String>[
        '3 on<InsertEvent> registers `_onX`; name it `_onInsert`',
        '6 on<CancelEvent> registers an inline handler; register a method `_onCancel`',
      ],
    );
  });

  test('ignores non-bloc classes, methods and other on calls', () {
    expect(
      violationMessages(
        BlocHandlersRule(),
        'class Helper {\n'
        '  Helper() {\n'
        '    on<InsertEvent>(_onX);\n'
        '  }\n'
        '}\n',
        path: path,
      ),
      isEmpty,
    );
    expect(
      violationMessages(
        BlocHandlersRule(),
        'class DeckFormBloc extends Bloc<E, S> {\n'
        '  void wire() {\n'
        '    on<InsertEvent>(_onX);\n'
        '  }\n'
        '}\n',
        path: path,
      ),
      isEmpty,
    );
    expect(
      run(
        '    this.on<InsertEvent>(_onX);\n'
        '    foo.on<InsertEvent>(_onX);\n'
        '    on<InsertEvent, DeckFormTagAddEvent>(_onX);\n'
        '    on(_onX);\n',
      ),
      isEmpty,
    );
  });

  test('passes a source without any on< text', () {
    expect(run('    add(X());\n'), isEmpty);
  });
}
