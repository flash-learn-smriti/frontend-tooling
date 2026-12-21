#!/usr/bin/env python3
"""Migrate a mockito test file to mocktail. Idempotent-ish; run once per file.

Usage: migrate_mocktail.py <test_file.dart> [more files...]
Deletes the sibling <name>.mocks.dart. Prints a summary line per file.
"""
import re
import sys
import os


def _match_balanced(s, open_idx, open_ch='(', close_ch=')'):
    """Return index just past the balanced close for the opener at open_idx."""
    depth = 0
    i = open_idx
    while i < len(s):
        if s[i] == open_ch:
            depth += 1
        elif s[i] == close_ch:
            depth -= 1
            if depth == 0:
                return i + 1
        i += 1
    raise ValueError('unbalanced')


def extract_and_strip_annotation(src):
    m = re.search(r'@Generate(Nice)?Mocks\s*\(', src)
    if not m:
        return src, []
    end = _match_balanced(src, src.index('(', m.start()))
    ann = src[m.start():end]
    # strip the leading generic type-witness, e.g. `(<MockSpec<dynamic>>[...`
    open_paren = ann.index('(')
    after = ann[open_paren + 1:]
    if after.lstrip().startswith('<'):
        lt = ann.index('<', open_paren)
        gt = _match_balanced(ann, lt, '<', '>')
        ann = ann[:lt] + ann[gt:]
    specs = []  # (mock_class_name, type_expr)
    for mm in re.finditer(
        r'MockSpec<\s*(.+?)\s*>\s*\(\s*(?:as:\s*#(\w+)\s*)?\)', ann):
        typ = mm.group(1).strip()
        alias = mm.group(2)
        name = alias if alias else 'Mock' + re.sub(r'<.*', '', typ)
        specs.append((name, typ))
    if not specs:
        inner = re.search(r'\[(.*)\]', ann, re.S)
        if inner:
            for t in inner.group(1).split(','):
                t = t.strip()
                if t:
                    specs.append(('Mock' + re.sub(r'<.*', '', t), t))
    # strip annotation + any trailing whitespace/newline it sat on
    src = src[:m.start()] + src[end:]
    src = re.sub(r'\n[ \t]*\n(void main)', r'\n\1', src, count=1)
    return src, specs


def strip_generic_after(src, keyword):
    """Replace `keyword<...>(` with `registerFallbackValue(` handling nested <>."""
    out = []
    i = 0
    pat = keyword + '<'
    while True:
        j = src.find(pat, i)
        if j == -1:
            out.append(src[i:])
            break
        out.append(src[i:j])
        # skip balanced <...>
        k = j + len(keyword)
        end = _match_balanced(src, k, '<', '>')
        out.append('registerFallbackValue')
        i = end
    return ''.join(out)


def wrap_closures(src):
    """Wrap the single argument of when/verify/verifyNever/untilCalled in `() =>`.

    mocktail passes the invocation as a closure, unlike mockito. Excludes
    `.when(` (freezed pattern matching), verifyZeroInteractions, reset, etc.
    """
    pat = re.compile(r'(?<![\w.])(when|verifyNever|verify|untilCalled)\(')
    # process right-to-left so insertion indices stay valid
    for mm in reversed(list(pat.finditer(src))):
        open_idx = mm.end() - 1
        rest = src[open_idx + 1:]
        if re.match(r'\s*\(\s*\)\s*=>', rest):  # already wrapped
            continue
        src = src[:open_idx + 1] + '() => ' + src[open_idx + 1:]
    return src


def transform_body(src):
    src = src.replace('argThat(', 'any(that: ')
    src = src.replace('captureThat(', 'captureAny(that: ')
    src = re.sub(r'\banyNamed\(', 'any(named: ', src)
    src = re.sub(r'\bcaptureAnyNamed\(', 'captureAny(named: ', src)
    # bare captureAny getter -> captureAny()
    src = re.sub(r'(?<![\w.])captureAny(?![\w(])', 'captureAny()', src)
    # bare any getter -> any()  (not .any(, not any(, not anyNamed)
    src = re.sub(r'(?<![\w.])any(?![\w(])', 'any()', src)
    # provideDummy<T>(  -> registerFallbackValue(
    if 'provideDummy<' in src:
        src = strip_generic_after(src, 'provideDummy')
    src = src.replace('provideDummy(', 'registerFallbackValue(')
    src = wrap_closures(src)
    return src


def fix_imports(src):
    lines = src.split('\n')
    out = []
    have_mocktail = any('package:mocktail/mocktail.dart' in l for l in lines)
    inserted = False
    for l in lines:
        s = l.strip()
        if s.startswith("import 'package:mockito/annotations.dart'"):
            continue
        if s.startswith("import 'package:mockito/mockito.dart'"):
            if not have_mocktail and not inserted:
                out.append("import 'package:mocktail/mocktail.dart';")
                inserted = True
            continue
        if re.match(r"import ['\"][^'\"]*\.mocks\.dart['\"];", s):
            continue
        out.append(l)
    if not have_mocktail and not inserted:
        # no mockito.dart line existed; put mocktail after first import
        for idx, l in enumerate(out):
            if l.strip().startswith('import '):
                out.insert(idx, "import 'package:mocktail/mocktail.dart';")
                break
    return '\n'.join(out)


def insert_mock_classes(src, specs):
    if not specs:
        return src
    decls = '\n'.join(
        f'class {name} extends Mock implements {typ} {{}}' for name, typ in specs)
    return re.sub(r'\nvoid main\(', '\n' + decls + '\n\nvoid main(', src, count=1)


def migrate(path):
    with open(path) as f:
        src = f.read()
    if 'package:mockito' not in src:
        return f'SKIP (no mockito): {path}'
    src, specs = extract_and_strip_annotation(src)
    src = fix_imports(src)
    src = transform_body(src)
    src = insert_mock_classes(src, specs)
    with open(path, 'w') as f:
        f.write(src)
    mocks = path[:-len('.dart')] + '.mocks.dart'
    if os.path.exists(mocks):
        os.remove(mocks)
    return f'OK  {len(specs)} mocks  {path}'


if __name__ == '__main__':
    for p in sys.argv[1:]:
        print(migrate(p))
