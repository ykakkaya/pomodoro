import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The app's logo row (timer icon + name) shown as every tab's AppBar title.
///
/// The name shrinks to an ellipsis instead of overflowing on narrow screens,
/// large text sizes, or next to several AppBar actions.
class AppBarTitle extends StatelessWidget {
  const AppBarTitle({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.timer_outlined, color: scheme.primary),
        const SizedBox(width: AppTheme.sm),
        Flexible(
          child: Text(
            'appName'.tr(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
