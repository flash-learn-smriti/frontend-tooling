/// Whether [path] is where a fixer or a phase commit may change files; with
/// [selfHosting] that includes `tool/agentctl`.
bool inAnyPackage(String path, {bool selfHosting = false}) =>
    path == 'pubspec.lock' ||
    path.startsWith('packages/') ||
    path.startsWith('apps/') ||
    (selfHosting && path.startsWith('tool/agentctl/'));
