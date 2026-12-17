import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../timer/timer_controller.dart';
import '../focus_sound.dart';
import '../settings_controller.dart';

IconData focusSoundIcon(FocusSound sound) => switch (sound) {
  FocusSound.none => Icons.volume_off_outlined,
  FocusSound.white => Icons.graphic_eq,
  FocusSound.pink => Icons.blur_on,
  FocusSound.brown => Icons.landscape_outlined,
  FocusSound.waves => Icons.waves,
};

/// Sound choice chips plus a volume slider. Used in Settings and in the quick
/// sheet on the timer screen. Picking a sound plays a short preview unless a
/// focus session is running (then the live sound switches over instead).
class FocusSoundPicker extends ConsumerWidget {
  const FocusSoundPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final timer = ref.read(timerProvider.notifier);
    final enabled = settings.focusSound != FocusSound.none;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppTheme.sm,
          runSpacing: AppTheme.sm,
          children: [
            for (final sound in FocusSound.values)
              ChoiceChip(
                avatar: Icon(focusSoundIcon(sound), size: 18),
                label: Text('sound.${sound.name}'.tr()),
                selected: settings.focusSound == sound,
                showCheckmark: false,
                onSelected: (_) {
                  controller.setFocusSound(sound);
                  if (sound != FocusSound.none) timer.previewFocusSound();
                },
              ),
          ],
        ),
        const SizedBox(height: AppTheme.md),
        Row(
          children: [
            Icon(
              Icons.volume_down,
              color: enabled ? scheme.onSurfaceVariant : scheme.outline,
            ),
            Expanded(
              child: Slider(
                value: settings.focusSoundVolume,
                label: 'settings.volume'.tr(),
                onChanged: enabled ? controller.setFocusSoundVolume : null,
                onChangeEnd: enabled ? (_) => timer.previewFocusSound() : null,
              ),
            ),
            Icon(
              Icons.volume_up,
              color: enabled ? scheme.onSurfaceVariant : scheme.outline,
            ),
          ],
        ),
      ],
    );
  }
}

/// Bottom sheet wrapper around [FocusSoundPicker] for the timer screen.
Future<void> showFocusSoundSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.lg,
          0,
          AppTheme.lg,
          AppTheme.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'settings.focusSound'.tr(),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: AppTheme.xs),
            Text(
              'settings.focusSoundDesc'.tr(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppTheme.lg),
            const FocusSoundPicker(),
          ],
        ),
      ),
    ),
  );
}
