bool inAnyPackage(String path, {bool selfHosting = false}) =>
    path == 'pubspec.lock' ||
    path.startsWith('packages/') ||
    path.startsWith('apps/') ||
    (selfHosting && path.startsWith('tool/agentctl/'));
