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

/// Ordered deep equality for plain values whose map entry order
/// matters, such as config rows and units: entries are compared in
/// iteration order, so reordering them is not equal. Lists are
/// compared element by element, as in [ergoDeepEquals].
bool ergoOrderedEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!ergoOrderedEquals(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    final otherEntries = b.entries.iterator;
    for (final entry in a.entries) {
      if (!otherEntries.moveNext()) return false;
      if (entry.key != otherEntries.current.key) return false;
      if (!ergoOrderedEquals(entry.value, otherEntries.current.value)) {
        return false;
      }
    }
    return true;
  }
  return a == b;
}

/// A hash code consistent with [ergoOrderedEquals]: map entries are
/// hashed in iteration order, so reordering them changes the hash of
/// an otherwise equal-looking map where order is significant.
int ergoOrderedHash(Object? value) {
  if (value is List) return Object.hashAll(value.map(ergoOrderedHash));
  if (value is Map) {
    return Object.hashAll(
      value.entries.map(
        (entry) => Object.hash(entry.key, ergoOrderedHash(entry.value)),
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
