import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import 'onboarding_controller.dart';

class _OnboardingPage {
  const _OnboardingPage({
    required this.icon,
    required this.titleKey,
    required this.bodyKey,
  });

  final IconData icon;
  final String titleKey;
  final String bodyKey;
}

const _pages = [
  _OnboardingPage(
    icon: Icons.timer_outlined,
    titleKey: 'onboarding.page1Title',
    bodyKey: 'onboarding.page1Body',
  ),
  _OnboardingPage(
    icon: Icons.format_list_bulleted,
    titleKey: 'onboarding.page2Title',
    bodyKey: 'onboarding.page2Body',
  ),
  _OnboardingPage(
    icon: Icons.tune,
    titleKey: 'onboarding.page3Title',
    bodyKey: 'onboarding.page3Body',
  ),
];

/// First-launch walkthrough shown before the routed app content, gated by
/// [onboardingProvider]. Presented directly inside [MaterialApp]'s `builder`
/// (not a go_router route) so it shares the app's theme/localization without
/// adding routing complexity for a one-time flow.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  bool get _isLast => _page == _pages.length - 1;

  void _next() {
    if (_isLast) {
      ref.read(onboardingProvider.notifier).complete();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  void _skip() => ref.read(onboardingProvider.notifier).complete();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.lg),
          child: Column(
            children: [
              Align(
                alignment: Alignment.topRight,
                child: TextButton(
                  onPressed: _isLast ? null : _skip,
                  child: Opacity(
                    opacity: _isLast ? 0 : 1,
                    child: Text('onboarding.skip'.tr()),
                  ),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _pages.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) {
                    final page = _pages[i];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            page.icon,
                            size: 56,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: AppTheme.xl),
                        Text(
                          page.titleKey.tr(),
                          textAlign: TextAlign.center,
                          style: textTheme.headlineLarge,
                        ),
                        const SizedBox(height: AppTheme.sm),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppTheme.md,
                          ),
                          child: Text(
                            page.bodyKey.tr(),
                            textAlign: TextAlign.center,
                            style: textTheme.bodyLarge?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pages.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _page ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page
                            ? scheme.primary
                            : scheme.outlineVariant,
                        borderRadius: BorderRadius.circular(
                          AppTheme.radiusFull,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppTheme.xl),
              FilledButton(
                onPressed: _next,
                child: Text(
                  (_isLast ? 'onboarding.getStarted' : 'onboarding.next').tr(),
                ),
              ),
              const SizedBox(height: AppTheme.md),
            ],
          ),
        ),
      ),
    );
  }
}
