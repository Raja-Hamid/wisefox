import 'package:shared_preferences/shared_preferences.dart';

/// Remembers whether the onboarding pages were seen, so they show on the
/// first launch only.
abstract class OnboardingStore {
  Future<bool> isSeen();

  Future<void> markSeen();
}

/// [OnboardingStore] backed by shared_preferences (`onboarding_seen`).
class SharedPrefsOnboardingStore implements OnboardingStore {
  static const String key = 'onboarding_seen';

  @override
  Future<bool> isSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(key) ?? false;
    } catch (_) {
      // Unreadable storage: showing onboarding again is harmless.
      return false;
    }
  }

  @override
  Future<void> markSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, true);
    } catch (_) {
      // Not worth blocking navigation over.
    }
  }
}

/// In-memory [OnboardingStore] for tests.
class InMemoryOnboardingStore implements OnboardingStore {
  bool seen;

  InMemoryOnboardingStore({this.seen = false});

  @override
  Future<bool> isSeen() async => seen;

  @override
  Future<void> markSeen() async => seen = true;
}
