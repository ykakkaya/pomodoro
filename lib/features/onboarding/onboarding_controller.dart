import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

/// Whether the first-launch onboarding has been completed (or skipped).
/// Seeded from disk via [initialOnboardingCompleteProvider] so the app never
/// flashes the onboarding flow for a returning user.
class OnboardingController extends Notifier<bool> {
  @override
  bool build() => ref.read(initialOnboardingCompleteProvider);

  Future<void> complete() async {
    if (state) return;
    state = true;
    await ref.read(prefsServiceProvider).saveOnboardingComplete(true);
  }
}

final onboardingProvider = NotifierProvider<OnboardingController, bool>(
  OnboardingController.new,
);
