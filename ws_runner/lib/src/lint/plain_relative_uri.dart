bool isPlainRelativeUri(String uri) =>
    uri.isNotEmpty &&
    !uri.startsWith('/') &&
    !uri.endsWith('/') &&
    !uri.endsWith('.') &&
    !uri.contains('//') &&
    !uri.contains('./') &&
    !uri.contains(r'\');
