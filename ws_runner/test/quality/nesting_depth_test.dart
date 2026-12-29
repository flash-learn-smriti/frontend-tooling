import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/nesting_depth.dart';

void main() {
  test('flags control nesting deeper than three', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''void f(bool a, bool b, bool c, bool d) {
  if (a) {
    for (;;) {
      while (b) {
        try {
          if (c) {}
        } catch (_) {}
      }
    }
  }
}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, hasLength(1));
    expect(context.findings.single.path, 'a.dart');
    expect(context.findings.single.line, 6);
    expect(context.findings.single.message, contains('5'));
  });

  test('allows exactly three nested controls and ignores flat else-if', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''void f(bool a, bool b, bool c) {
  if (a) {
    for (;;) {
      while (b) {}
    }
  } else if (c) {}
}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, isEmpty);
  });

  test('counts nested collection if elements', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''void f(bool value) {
  final values = [
    if (value) [
      if (value) [
        if (value) [
          if (value) 1,
        ],
      ],
    ],
  ];
}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, hasLength(1));
    expect(context.findings.single.message, contains('4'));
  });

  test('counts ternaries and switch/catch control nesting', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''void f(bool a, bool b) {
  if (a) {
    final int x = b ? 1 : 2;
    switch (x) {
      case 1:
        try { run(); } catch (_) { if (b) recover(); }
    }
  }
}
void run() {}
void recover() {}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, hasLength(1));
    expect(context.findings.single.message, contains('5'));
  });

  test('counts try and catch separately and reports deepest catch if', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''void f(bool a) {
  try {
    run();
  } catch (_) {
    if (a) {
      if (a) {
        if (a) {}
      }
    }
  }
}
void run() {}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, hasLength(1));
    expect(context.findings.single.line, 7);
    expect(context.findings.single.message, contains('5'));
  });

  test(
    'counts condition ternaries without nesting them in the then branch',
    () {
      final QualityContext context = QualityContext(<String, String>{
        'a.dart': '''void f(bool a, bool b, bool c) {
  if (a ? b : c) {
    if (b) {
      if (c) {
        if (a) {}
      }
    }
  }
}
void g(bool a, bool b, bool c) {
  if (a) {
    if (b) {} else if (c) {
      if (a) {}
    }
  }
}
''',
      });
      checkNestingDepth(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.line, 5);
      expect(context.findings.single.message, contains('4'));
    },
  );

  test('closure parent and declarative widget nesting do not add depth', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''Widget build(bool a) => Column(children: [
  Container(child: Builder(builder: (_) => Text(a ? 'a' : 'b'))),
]);
void f(bool a) {
  if (a) {
    callback(() {
      if (a) {
        for (;;) {
          while (a) {}
        }
      }
    });
  }
}
void flat(bool a, bool b, bool c, bool d, bool e) {
  if (a) {} else if (b) {} else if (c) {} else if (d) {} else if (e) {}
}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, isEmpty);
  });

  test(
    'checks closure depth independently and ignores flat else-if chains',
    () {
      final QualityContext context = QualityContext(<String, String>{
        'a.dart': '''void f(bool a, bool b, bool c, bool d, bool e) {
  callback(() {
    if (a) {
      for (;;) {
        while (b) {
          if (c) {}
        }
      }
    }
  });
  if (a) {} else if (b) {} else if (c) {} else if (d) {} else if (e) {}
}
''',
      });
      checkNestingDepth(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.line, 6);
    },
  );

  test('reports only target files', () {
    final QualityContext context = QualityContext(
      <String, String>{
        'a.dart':
            'void f(bool a) { if (a) { if (a) { if (a) { if (a) {} } } } }',
        'b.dart':
            'void g(bool a) { if (a) { if (a) { if (a) { if (a) {} } } } }',
      },
      targets: <String>{'b.dart'},
    );
    checkNestingDepth(context);
    expect(
      context.findings.map((QualityFinding finding) => finding.path),
      <String>['b.dart'],
    );
  });

  test('counts controls inside if-case guards', () {
    final QualityContext context = QualityContext(<String, String>{
      'lib/a.dart': 'void f(Object x, bool a) { if (a) { if (a) { if (x case int _ when (a ? a : a)) {} } } }',
    });
    checkNestingDepth(context);
    expect(context.findings.single.message, contains('depth 4'));
  });

  test('counts do-while bodies as control nesting', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''void f(bool a) {
  if (a) {
    if (a) {
      do {
        if (a) {}
      } while (a);
    }
  }
}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, hasLength(1));
    expect(context.findings.single.line, 5);
    expect(
      context.findings.single.message,
      'Control nesting depth 4 (more than 3)',
    );
  });

  test('counts switch expressions as control nesting', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''void f(bool a, int v) {
  if (a) {
    if (a) {
      if (a) {
        final int x = switch (v) { _ => 1 };
      }
    }
  }
}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, hasLength(1));
    expect(context.findings.single.line, 5);
    expect(
      context.findings.single.message,
      'Control nesting depth 4 (more than 3)',
    );
  });

  test('counts for elements inside collection literals', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''void f(bool a, List<int> xs) {
  if (a) {
    if (a) {
      if (a) {
        final List<int> ys = [for (final int x in xs) x];
      }
    }
  }
}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, hasLength(1));
    expect(context.findings.single.line, 5);
    expect(
      context.findings.single.message,
      'Control nesting depth 4 (more than 3)',
    );
  });

  test('counts finally blocks as nested under their try', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''void f(bool a) {
  if (a) {
    try {
      run();
    } finally {
      if (a) {
        if (a) {}
      }
    }
  }
}
void run() {}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, hasLength(1));
    expect(context.findings.single.line, 7);
    expect(
      context.findings.single.message,
      'Control nesting depth 4 (more than 3)',
    );
  });

  test('counts a plain else branch as nested under its if', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''void f(bool a) {
  if (a) {
  } else {
    if (a) {
      if (a) {
        if (a) {}
      }
    }
  }
}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, hasLength(1));
    expect(context.findings.single.line, 6);
    expect(
      context.findings.single.message,
      'Control nesting depth 4 (more than 3)',
    );
  });

  test('reports the first of several equally deep controls', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''void f(bool a) {
  if (a) {
    if (a) {
      if (a) {
        if (a) {}
        if (a) {}
      }
    }
  }
}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, hasLength(1));
    expect(context.findings.single.line, 5);
  });

  test('counts constructor bodies', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''class A {
  A(bool a) {
    if (a) {
      if (a) {
        if (a) {
          if (a) {}
        }
      }
    }
  }
}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, hasLength(1));
    expect(context.findings.single.line, 6);
    expect(
      context.findings.single.message,
      'Control nesting depth 4 (more than 3)',
    );
  });

  test('counts nested ternaries in expression bodies', () {
    final QualityContext context = QualityContext(<String, String>{
      'a.dart': '''class A {
  int m(bool a) => a ? (a ? (a ? (a ? 1 : 2) : 3) : 4) : 5;
}
''',
    });
    checkNestingDepth(context);
    expect(context.findings, hasLength(1));
    expect(context.findings.single.line, 2);
    expect(
      context.findings.single.message,
      'Control nesting depth 4 (more than 3)',
    );
  });

  test('returns no findings without sources', () {
    final QualityContext context = QualityContext(<String, String>{});
    checkNestingDepth(context);
    expect(context.findings, isEmpty);
  });
}
