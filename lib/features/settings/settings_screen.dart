import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_accent.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bar_title.dart';
import '../pro/paywall_sheet.dart';
import '../pro/pro_controller.dart';
import 'settings_controller.dart';
import 'widgets/focus_sound_picker.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final isPro = ref.watch(proProvider.select((s) => s.isPro));

    return Scaffold(
      appBar: AppBar(titleSpacing: AppTheme.lg, title: const AppBarTitle()),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.lg,
            AppTheme.sm,
            AppTheme.lg,
            AppTheme.xxl,
          ),
          children: [
            Text(
              'settings.title'.tr(),
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: AppTheme.xs),
            Text(
              'settings.subtitle'.tr(),
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppTheme.xl),

            // ---- Timer durations (Pro-gated) ----
            _SectionHeader(
              icon: Icons.schedule,
              title: 'settings.durations'.tr(),
              trailing: isPro ? null : const _ProPill(),
            ),
            const SizedBox(height: AppTheme.md),
            _LockableSection(
              locked: !isPro,
              onLockedTap: () => showProPaywall(context),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.lg),
                  child: Column(
                    children: [
                      _DurationSlider(
                        label: 'settings.focus'.tr(),
                        value: settings.focusMinutes,
                        min: 1,
                        max: 60,
                        color: scheme.primary,
                        onChanged: controller.setFocusMinutes,
                      ),
                      const SizedBox(height: AppTheme.lg),
                      _DurationSlider(
                        label: 'settings.shortBreak'.tr(),
                        value: settings.shortBreakMinutes,
                        min: 1,
                        max: 15,
                        color: scheme.secondary,
                        onChanged: controller.setShortBreakMinutes,
                      ),
                      const SizedBox(height: AppTheme.lg),
                      _DurationSlider(
                        label: 'settings.longBreak'.tr(),
                        value: settings.longBreakMinutes,
                        min: 5,
                        max: 45,
                        color: scheme.tertiary,
                        onChanged: controller.setLongBreakMinutes,
                      ),
                      const Divider(height: AppTheme.xl),
                      _StepperRow(
                        label: 'settings.longBreakInterval'.tr(),
                        value: settings.longBreakInterval,
                        suffix: 'settings.sessions'.tr(
                          args: ['${settings.longBreakInterval}'],
                        ),
                        min: 2,
                        max: 8,
                        onChanged: controller.setLongBreakInterval,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppTheme.xl),

            // ---- Daily goal ----
            _SectionHeader(
              icon: Icons.flag_outlined,
              title: 'settings.goal'.tr(),
            ),
            const SizedBox(height: AppTheme.md),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _StepperRow(
                      label: 'settings.dailyGoal'.tr(),
                      value: settings.dailyGoal,
                      suffix: '',
                      min: 1,
                      max: 16,
                      onChanged: controller.setDailyGoal,
                    ),
                    const SizedBox(height: AppTheme.xs),
                    Text(
                      'settings.dailyGoalDesc'.tr(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppTheme.xl),

            // ---- Focus sound ----
            _SectionHeader(
              icon: Icons.headphones_outlined,
              title: 'settings.focusSound'.tr(),
            ),
            const SizedBox(height: AppTheme.md),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'settings.focusSoundDesc'.tr(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppTheme.md),
                    const FocusSoundPicker(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppTheme.xl),

            // ---- Appearance ----
            _SectionHeader(
              icon: Icons.palette_outlined,
              title: 'settings.appearance'.tr(),
            ),
            const SizedBox(height: AppTheme.md),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: settings.darkMode,
                      onChanged: controller.setDarkMode,
                      title: Text(
                        'settings.darkMode'.tr(),
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      subtitle: Text('settings.darkModeDesc'.tr()),
                    ),
                    const Divider(height: AppTheme.lg),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: settings.autoStart,
                      onChanged: controller.setAutoStart,
                      title: Text(
                        'settings.autoStart'.tr(),
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      subtitle: Text('settings.autoStartDesc'.tr()),
                    ),
                    const SizedBox(height: AppTheme.md),
                    Text(
                      'settings.accentColor'.tr(),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: AppTheme.md),
                    Row(
                      children: [
                        for (final accent in AppAccent.values)
                          Padding(
                            padding: const EdgeInsets.only(right: AppTheme.md),
                            child: _AccentDot(
                              accent: accent,
                              selected: settings.accent == accent,
                              onTap: () => controller.setAccent(accent),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppTheme.xl),

            // ---- Language ----
            _SectionHeader(
              icon: Icons.language,
              title: 'settings.language'.tr(),
            ),
            const SizedBox(height: AppTheme.md),
            Card(
              child: RadioGroup<Locale>(
                groupValue: context.locale,
                onChanged: (l) {
                  if (l != null) context.setLocale(l);
                },
                child: Column(
                  children: [
                    for (final locale in context.supportedLocales)
                      RadioListTile<Locale>(
                        value: locale,
                        title: Text('language.${locale.languageCode}'.tr()),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, color: scheme.primary, size: 22),
        const SizedBox(width: AppTheme.sm),
        Text(title, style: Theme.of(context).textTheme.headlineMedium),
        if (trailing != null) ...[
          const SizedBox(width: AppTheme.sm),
          trailing!,
        ],
      ],
    );
  }
}

/// Small "PRO" pill used to flag Pro-only sections.
class _ProPill extends StatelessWidget {
  const _ProPill();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.sm, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock, size: 12, color: scheme.primary),
          const SizedBox(width: 4),
          Text(
            'pro.badge'.tr(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Wraps a [child] that is interactive only for Pro users. When [locked], the
/// inner controls are dimmed and disabled, and tapping anywhere opens the
/// paywall via [onLockedTap].
class _LockableSection extends StatelessWidget {
  const _LockableSection({
    required this.locked,
    required this.onLockedTap,
    required this.child,
  });

  final bool locked;
  final VoidCallback onLockedTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!locked) return child;
    return Stack(
      children: [
        // Disable the real controls so drags/taps don't slip through.
        Opacity(opacity: 0.55, child: AbsorbPointer(child: child)),
        // Transparent tap layer that routes any interaction to the paywall.
        Positioned.fill(
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppTheme.lg),
              onTap: onLockedTap,
            ),
          ),
        ),
      ],
    );
  }
}

class _DurationSlider extends StatelessWidget {
  const _DurationSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.color,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final Color color;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
            ),
            Text(
              'settings.minutes'.tr(args: ['$value']),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: color,
            thumbColor: color,
            overlayColor: color.withValues(alpha: 0.15),
          ),
          child: Slider(
            value: value.toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: max - min,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
      ],
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.suffix,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final String suffix;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
        ),
        IconButton.filledTonal(
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 36,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        IconButton.filledTonal(
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

class _AccentDot extends StatelessWidget {
  const _AccentDot({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final AppAccent accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: accent.color,
          shape: BoxShape.circle,
          border: selected ? Border.all(color: scheme.surface, width: 3) : null,
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: accent.color.withValues(alpha: 0.5),
                    blurRadius: 0,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: selected
            ? const Icon(Icons.check, color: Colors.white, size: 20)
            : null,
      ),
    );
  }
}
