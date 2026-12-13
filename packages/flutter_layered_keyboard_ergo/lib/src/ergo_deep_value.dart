/// Deep equality for the plain values a [Object] config field can
/// hold: scalars, lists and maps, compared element by element.
bool ergoDeepEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!ergoDeepEquals(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key)) return false;
      if (!ergoDeepEquals(entry.value, b[entry.key])) return false;
    }
    return true;
  }
  return a == b;
}

/// A hash code consistent with [ergoDeepEquals] for lists and maps.
int ergoDeepHash(Object? value) {
  if (value is List) return Object.hashAll(value.map(ergoDeepHash));
  if (value is Map) {
    return Object.hashAllUnordered(
      value.entries.map(
        (entry) => Object.hash(entry.key, ergoDeepHash(entry.value)),
      ),
    );
  }
  return value.hashCode;
}

/// A deep copy of a plain config value: lists and maps are copied,
/// scalars are returned as they are.
Object? ergoDeepCopy(Object? value) {
  if (value is List) {
    return <Object?>[for (final element in value) ergoDeepCopy(element)];
  }
  if (value is Map) {
    return <String, Object?>{
      for (final entry in value.entries)
        entry.key.toString(): ergoDeepCopy(entry.value),
    };
  }
  return value;
}

/// True when [value] is the `$unset` sentinel string.
bool ergoIsUnset(Object? value) => value is String && value == r'$unset';
