class SemanticVersion implements Comparable<SemanticVersion> {
  const SemanticVersion._(this.major, this.minor, this.patch, this.prerelease);

  static final _pattern = RegExp(
    r'^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)'
    r'(?:-([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?'
    r'(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$',
  );
  static final _numeric = RegExp(r'^\d+$');

  final int major;
  final int minor;
  final int patch;
  final List<String> prerelease;

  bool get isPrerelease => prerelease.isNotEmpty;

  static SemanticVersion? tryParse(String input) {
    var value = input.trim();
    if (value.startsWith('v')) value = value.substring(1);
    final match = _pattern.firstMatch(value);
    if (match == null) return null;

    final major = int.tryParse(match.group(1)!);
    final minor = int.tryParse(match.group(2)!);
    final patch = int.tryParse(match.group(3)!);
    if (major == null || minor == null || patch == null) return null;

    final prerelease = match.group(4)?.split('.') ?? const <String>[];
    for (final identifier in prerelease) {
      if (_numeric.hasMatch(identifier) &&
          identifier.length > 1 &&
          identifier.startsWith('0')) {
        return null;
      }
    }
    return SemanticVersion._(major, minor, patch, prerelease);
  }

  @override
  int compareTo(SemanticVersion other) {
    final core = major.compareTo(other.major);
    if (core != 0) return core;
    final minorOrder = minor.compareTo(other.minor);
    if (minorOrder != 0) return minorOrder;
    final patchOrder = patch.compareTo(other.patch);
    if (patchOrder != 0) return patchOrder;

    if (prerelease.isEmpty) return other.prerelease.isEmpty ? 0 : 1;
    if (other.prerelease.isEmpty) return -1;

    final length = prerelease.length < other.prerelease.length
        ? prerelease.length
        : other.prerelease.length;
    for (var index = 0; index < length; index++) {
      final left = prerelease[index];
      final right = other.prerelease[index];
      if (left == right) continue;
      final leftNumeric = _numeric.hasMatch(left);
      final rightNumeric = _numeric.hasMatch(right);
      if (leftNumeric && rightNumeric) {
        final numericOrder = left.length.compareTo(right.length);
        return numericOrder != 0 ? numericOrder : left.compareTo(right);
      }
      if (leftNumeric != rightNumeric) return leftNumeric ? -1 : 1;
      return left.compareTo(right);
    }
    return prerelease.length.compareTo(other.prerelease.length);
  }

  @override
  String toString() {
    final suffix = isPrerelease ? '-${prerelease.join('.')}' : '';
    return '$major.$minor.$patch$suffix';
  }
}
