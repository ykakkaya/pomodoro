import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import 'pro_controller.dart';

/// Opens the Pro upsell as a modal bottom sheet. Call this whenever a locked
/// (Pro-only) action is attempted by a free user.
Future<void> showProPaywall(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _PaywallSheet(),
  );
}

class _PaywallSheet extends ConsumerWidget {
  const _PaywallSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final pro = ref.watch(proProvider);
    final controller = ref.read(proProvider.notifier);

    // Close the sheet and confirm once Pro is unlocked (purchase or restore).
    ref.listen(proProvider.select((s) => s.isPro), (prev, next) {
      if (next && (prev == false)) {
        Navigator.of(context).maybePop();
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(SnackBar(content: Text('pro.thanks'.tr())));
      }
    });

    final buyLabel = pro.purchasePending
        ? 'pro.buyLoading'.tr()
        : (pro.price != null
              ? 'pro.buy'.tr(args: [pro.price!])
              : 'pro.cta'.tr());

    final canBuy =
        pro.storeAvailable && pro.product != null && !pro.purchasePending;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.lg,
          AppTheme.sm,
          AppTheme.lg,
          AppTheme.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.md,
                  vertical: AppTheme.xs,
                ),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'pro.badge'.tr(),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppTheme.lg),
            Text(
              'pro.title'.tr(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: AppTheme.xs),
            Text(
              'pro.tagline'.tr(),
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppTheme.xl),
            _Feature(text: 'pro.feature1'.tr()),
            _Feature(text: 'pro.feature2'.tr()),
            _Feature(text: 'pro.feature3'.tr()),
            const SizedBox(height: AppTheme.xl),
            if (!pro.storeAvailable)
              Padding(
                padding: const EdgeInsets.only(bottom: AppTheme.md),
                child: Text(
                  'pro.unavailable'.tr(),
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: scheme.error),
                ),
              ),
            FilledButton(
              onPressed: canBuy ? controller.buy : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: pro.purchasePending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(buyLabel),
            ),
            TextButton(
              onPressed: pro.purchasePending ? null : controller.restore,
              child: Text('pro.restore'.tr()),
            ),
            const SizedBox(height: AppTheme.xs),
            // Auto-renew disclosure (required by App Store / Play review).
            Text(
              'pro.legal'.tr(),
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.md),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: scheme.primary, size: 22),
          const SizedBox(width: AppTheme.md),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}
