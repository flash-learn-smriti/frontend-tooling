class ModelPrice {
  const ModelPrice({
    required this.input,
    required this.output,
    required this.cacheRead,
    this.longPromptAbove,
    this.long,
  });

  final double input;
  final double output;
  final double cacheRead;

  final int? longPromptAbove;
  final ModelPrice? long;

  ModelPrice forPrompt(int prompt) {
    final int? above = longPromptAbove;
    final ModelPrice? l = long;
    return above != null && l != null && prompt > above ? l : this;
  }

  double promptCost({
    required int input,
    required int cacheRead,
    required int cacheWrite5m,
    required int cacheWrite1h,
  }) =>
      (input * this.input +
          cacheRead * this.cacheRead +
          cacheWrite5m * this.input * 1.25 +
          cacheWrite1h * this.input * 2) /
      1e6;

  double outputCost(int tokens) => tokens * output / 1e6;
}

/// ponytail: A model not listed falls back to the CLI's own figure.
const Map<String, ModelPrice> modelPrices = <String, ModelPrice>{
  'claude-opus-5-5': ModelPrice(input: 4, output: 20, cacheRead: 0.2),
  'claude-sonnet-5-5': ModelPrice(input: 2, output: 10, cacheRead: 0.1),
  'claude-haiku-5-5': ModelPrice(
    input: 0.1,
    output: 0.5,
    cacheRead: 0.01,
    longPromptAbove: 100000,
    long: ModelPrice(input: 0.5, output: 2.5, cacheRead: 0.05),
  ),
};

ModelPrice? priceOf(String model) {
  for (final MapEntry<String, ModelPrice> e in modelPrices.entries) {
    if (model.startsWith(e.key)) {
      return e.value;
    }
  }
  return null;
}
