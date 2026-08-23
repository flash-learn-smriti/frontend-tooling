#!/usr/bin/env python3
"""Convert plain `extends Mock implements XBloc/XCubit` to MockBloc/MockCubit.

MockBloc<Event,State>/MockCubit<State> from bloc_test auto-handle stream/state/
close, which plain mocktail Mocks don't. Ensures bloc_test import present.
"""
import re
import sys

BLOC = re.compile(
    r'class (Mock\w+) extends Mock implements (\w+)Bloc \{\}')
CUBIT = re.compile(
    r'class (Mock\w+) extends Mock implements (\w+)Cubit \{\}')


def convert(path):
    with open(path) as f:
        src = f.read()
    orig = src
    src = BLOC.sub(
        lambda m: f'class {m.group(1)} extends '
        f'MockBloc<{m.group(2)}Event, {m.group(2)}State> '
        f'implements {m.group(2)}Bloc {{}}', src)
    src = CUBIT.sub(
        lambda m: f'class {m.group(1)} extends '
        f'MockCubit<{m.group(2)}State> implements {m.group(2)}Cubit {{}}', src)
    if src == orig:
        return None
    if 'package:bloc_test/bloc_test.dart' not in src:
        # add import after the first import line
        src = re.sub(
            r"(import [^\n]*;\n)",
            r"\1import 'package:bloc_test/bloc_test.dart';\n",
            src, count=1)
    with open(path, 'w') as f:
        f.write(src)
    return path


if __name__ == '__main__':
    for p in sys.argv[1:]:
        r = convert(p)
        if r:
            print(f'converted {r}')
