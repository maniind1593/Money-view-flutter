import 'package:flutter_test/flutter_test.dart';
import 'package:money_view_flutter/app_update.dart';

void main() {
  group('compareAppVersions', () {
    test('detects a newer semantic version', () {
      expect(compareAppVersions('1.0.2', '1.0.1'), greaterThan(0));
    });

    test('detects an older semantic version', () {
      expect(compareAppVersions('1.0.1', '1.0.2'), lessThan(0));
    });

    test('treats missing patch components as zero', () {
      expect(compareAppVersions('1.2', '1.2.0'), 0);
    });

    test('ignores build metadata when comparing app versions', () {
      expect(compareAppVersions('1.2.3+8', '1.2.3+7'), 0);
    });

    test('handles versions with a leading v', () {
      expect(compareAppVersions('v1.2.4', '1.2.3'), greaterThan(0));
    });
  });
}
