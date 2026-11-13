/// Token usage of one `claude -p` run.
class Usage {
  const Usage({
    this.input = 0,
    this.output = 0,
    this.cacheRead = 0,
    this.cacheWrite = 0,
  });

  factory Usage.fromResult(Map<String, Object?>? usage) {
    int n(String k) => (usage?[k] as num?)?.toInt() ?? 0;
    return Usage(
      input: n('input_tokens'),
      output: n('output_tokens'),
      cacheRead: n('cache_read_input_tokens'),
      cacheWrite: n('cache_creation_input_tokens'),
    );
  }

  factory Usage.fromJson(Map<String, Object?> j) => Usage(
    input: (j['input'] as num?)?.toInt() ?? 0,
    output: (j['output'] as num?)?.toInt() ?? 0,
    cacheRead: (j['cache_read'] as num?)?.toInt() ?? 0,
    cacheWrite: (j['cache_write'] as num?)?.toInt() ?? 0,
  );

  final int input;
  final int output;
  final int cacheRead;
  final int cacheWrite;

  /// Every token the run processed, cache reads included.
  int get total => input + output + cacheRead + cacheWrite;

  /// The context one API call sent: everything but its output.
  int get context => input + cacheRead + cacheWrite;

  Usage operator +(Usage o) => Usage(
    input: input + o.input,
    output: output + o.output,
    cacheRead: cacheRead + o.cacheRead,
    cacheWrite: cacheWrite + o.cacheWrite,
  );

  @override
  bool operator ==(Object other) =>
      other is Usage &&
      other.input == input &&
      other.output == output &&
      other.cacheRead == cacheRead &&
      other.cacheWrite == cacheWrite;

  @override
  int get hashCode => Object.hash(input, output, cacheRead, cacheWrite);

  Map<String, Object?> toJson() => {
    'input': input,
    'output': output,
    'cache_read': cacheRead,
    'cache_write': cacheWrite,
    'total': total,
  };
}
