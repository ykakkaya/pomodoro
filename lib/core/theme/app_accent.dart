import 'package:material_ui/material_ui.dart';

/// Selectable accent colors shown in the Settings "Accent color" picker.
/// The first value (deep purple) is the Momentum default from the Stitch design.
enum AppAccent {
  purple(0xFF4F378A),
  red(0xFFEF4444),
  green(0xFF10B981),
  blue(0xFF3B82F6),
  amber(0xFFF59E0B);

  const AppAccent(this.value);

  /// ARGB seed color used to generate the Material 3 [ColorScheme].
  final int value;

  Color get color => Color(value);

  static AppAccent fromName(String? name) {
    return AppAccent.values.firstWhere(
      (a) => a.name == name,
      orElse: () => AppAccent.purple,
    );
  }
}
