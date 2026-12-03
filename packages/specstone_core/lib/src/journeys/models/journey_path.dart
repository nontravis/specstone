/// One route from the start to a step with no follower.
final class JourneyPath {
  const new({required this.steps, required this.via});

  /// Step indexes from the start.
  final List<int> steps;

  /// Indexes of the steps on the path that left by their `then:` edge, in
  /// path order.
  final List<int> via;

  @override
  // ignore: avoid_equals_and_hash_code_on_mutable_classes // all fields final
  bool operator ==(Object other) =>
      other is JourneyPath &&
      _sameInts(other.steps, steps) &&
      _sameInts(other.via, via);

  @override
  // ignore: avoid_equals_and_hash_code_on_mutable_classes // all fields final
  int get hashCode => Object.hash(Object.hashAll(steps), Object.hashAll(via));
}

bool _sameInts(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
