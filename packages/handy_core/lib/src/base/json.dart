/// What the website sends. Read by name, so an older app keeps working when an answer gains something new.
typedef Json = Map<String, dynamic>;

extension JsonReading on Json {
  String str(String key, [String otherwise = '']) => _read<String>(key) ?? otherwise;
  String? maybe(String key) {
    final value = _read<String>(key);
    return value == null || value.isEmpty ? null : value;
  }

  int whole(String key, [int otherwise = 0]) => maybeWhole(key) ?? otherwise;
  int? maybeWhole(String key) => _read<num>(key)?.round();
  double number(String key) => _read<num>(key)?.toDouble() ?? 0;
  bool flag(String key) => _read<bool>(key) ?? false;
  Json? child(String key) => _read<Map>(key)?.cast<String, dynamic>();
  List<Json> list(String key) => listOf(_read<List>(key));
  List<String> strings(String key) => _read<List>(key)?.whereType<String>().toList() ?? const [];
  DateTime? time(String key) => maybe(key) == null ? null : DateTime.tryParse(this[key] as String);

  T? _read<T>(String key) {
    final Object? value = this[key];
    assert(value == null || value is T, '"$key" is a ${value.runtimeType}, read as a $T');
    assert(() {
      if (isNotEmpty && !containsKey(key)) unsentFields.add('$key — of {${keys.take(5).join(', ')}}');
      return true;
    }());
    return value is T ? value : null;
  }
}

/// In development: what screens looked for and the website didn't send. Most are fields that only some answers have.
final unsentFields = <String>{};

List<Json> listOf(Object? value) => value is List ? [for (final v in value) if (v is Map) v.cast<String, dynamic>()] : const [];
