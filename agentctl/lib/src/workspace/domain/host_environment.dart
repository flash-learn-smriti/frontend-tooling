abstract interface class HostEnvironment {
  String? operator [](String key);

  Map<String, String> get all;
}
