import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_accent.dart';
import '../../core/theme/app_theme.dart';
import 'settings_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppTheme.lg,
        title: Row(
          children: [
            Icon(Icons.timer_outlined, color: scheme.primary),
            const SizedBox(width: AppTheme.sm),
            Text(
              'appName'.tr(),
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              AppTheme.lg, AppTheme.sm, AppTheme.lg, AppTheme.xxl),
          children: [
            Text('settings.title'.tr(),
                style: Theme.of(context).textTheme.headlineLarge),
            const SizedBox(height: AppTheme.xs),
            Text(
              'settings.subtitle'.tr(),
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppTheme.xl),

            // ---- Timer durations ----
            _SectionHeader(icon: Icons.schedule, title: 'settings.durations'.tr()),
            const SizedBox(height: AppTheme.md),
            Card(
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
                      suffix: 'settings.sessions'
                          .tr(args: ['${settings.longBreakInterval}']),
                      min: 2,
                      max: 8,
                      onChanged: controller.setLongBreakInterval,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppTheme.xl),

            // ---- Appearance ----
            _SectionHeader(
                icon: Icons.palette_outlined, title: 'settings.appearance'.tr()),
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
                      title: Text('settings.darkMode'.tr(),
                          style: Theme.of(context).textTheme.bodyLarge),
                      subtitle: Text('settings.darkModeDesc'.tr()),
                    ),
                    const Divider(height: AppTheme.lg),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: settings.autoStart,
                      onChanged: controller.setAutoStart,
                      title: Text('settings.autoStart'.tr(),
                          style: Theme.of(context).textTheme.bodyLarge),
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
                icon: Icons.language, title: 'settings.language'.tr()),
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
            const SizedBox(height: AppTheme.xl),

            // ---- Deep work banner ----
            Container(
              height: 120,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                gradient: LinearGradient(
                  colors: [scheme.primary, scheme.tertiary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              padding: const EdgeInsets.all(AppTheme.lg),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'settings.deepWorkMode'.tr(),
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: AppTheme.xs),
                  Text(
                    'settings.deepWorkDesc'.tr(),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: scheme.onPrimary.withValues(alpha: 0.9),
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, color: scheme.primary, size: 22),
        const SizedBox(width: AppTheme.sm),
        Text(title, style: Theme.of(context).textTheme.headlineMedium),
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
            Text(label,
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(color: scheme.onSurfaceVariant)),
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
          child: Text('$value',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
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
          border: selected
              ? Border.all(color: scheme.surface, width: 3)
              : null,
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
