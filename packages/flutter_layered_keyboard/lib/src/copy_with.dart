/// Marks an argument of a `copyWith` that was left out.
///
/// Every public `copyWith` is a getter of a function type with the real types
/// of the fields, over a private method whose parameters are `Object?` and
/// default to this. So leaving a field out keeps it, null clears one that may
/// be null, and the compiler still checks what is passed.
const Object unset = Object();

/// [argument], or [current] when it was left [unset].
T given<T>(Object? argument, T current) =>
    identical(argument, unset) ? current : argument as T;
