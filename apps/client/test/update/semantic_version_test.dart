import 'package:flutter_test/flutter_test.dart';

import 'package:qingluan/features/settings/semantic_version.dart';

void main() {
  group('SemanticVersion', () {
    test('orders prerelease identifiers numerically', () {
      final alpha2 = SemanticVersion.tryParse('v0.2.0-alpha.2')!;
      final alpha10 = SemanticVersion.tryParse('0.2.0-alpha.10')!;
      final beta = SemanticVersion.tryParse('0.2.0-beta.1')!;
      final stable = SemanticVersion.tryParse('0.2.0')!;

      expect(alpha10.compareTo(alpha2), greaterThan(0));
      expect(beta.compareTo(alpha10), greaterThan(0));
      expect(stable.compareTo(beta), greaterThan(0));
    });

    test('ignores build metadata and compares core versions first', () {
      final first = SemanticVersion.tryParse('1.2.3+build.1')!;
      final second = SemanticVersion.tryParse('1.2.3+build.9')!;
      final nextPatch = SemanticVersion.tryParse('1.2.4-alpha.1')!;

      expect(first.compareTo(second), 0);
      expect(nextPatch.compareTo(first), greaterThan(0));
      expect(first.toString(), '1.2.3');
    });

    test('rejects invalid core and prerelease numeric identifiers', () {
      expect(SemanticVersion.tryParse('1.02.3'), isNull);
      expect(SemanticVersion.tryParse('1.2'), isNull);
      expect(SemanticVersion.tryParse('1.2.3-alpha.01'), isNull);
      expect(SemanticVersion.tryParse('latest'), isNull);
    });
  });
}
