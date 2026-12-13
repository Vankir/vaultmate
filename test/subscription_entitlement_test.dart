import 'package:flutter_test/flutter_test.dart';
import 'package:obsi/src/screens/settings/settings_controller.dart';

/// Entitlement rules for #73: Play decides once it has answered, the cached
/// status may only bridge the window before that.
void main() {
  group('SettingsController.resolvePremium', () {
    test('Play decides once it has answered', () {
      expect(
        SettingsController.resolvePremium(
          playAnswered: true,
          playActive: false,
          cachedStatus: 'active',
        ),
        isFalse,
        reason: 'a cancelled subscription must not stay Premium via the cache',
      );
      expect(
        SettingsController.resolvePremium(
          playAnswered: true,
          playActive: true,
          cachedStatus: 'inactive',
        ),
        isTrue,
      );
    });

    test('cached status only bridges the window before Play answers', () {
      expect(
        SettingsController.resolvePremium(
          playAnswered: false,
          playActive: false,
          cachedStatus: 'active',
        ),
        isTrue,
        reason: 'no paywall flash on a cold start for a paying user',
      );
      expect(
        SettingsController.resolvePremium(
          playAnswered: false,
          playActive: false,
          cachedStatus: 'inactive',
        ),
        isFalse,
      );
      expect(
        SettingsController.resolvePremium(
          playAnswered: false,
          playActive: false,
          cachedStatus: null,
        ),
        isFalse,
      );
    });

    test('an active answer from Play wins even before it has fully answered',
        () {
      expect(
        SettingsController.resolvePremium(
          playAnswered: false,
          playActive: true,
          cachedStatus: null,
        ),
        isTrue,
        reason: 'debug builds unlock Premium in SubscriptionManager without a '
            'purchase',
      );
    });
  });
}
