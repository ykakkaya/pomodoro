/// Ambient sound looped during focus sessions. The clips are generated noise
/// loops bundled under `assets/sounds/`.
enum FocusSound {
  none(null),
  white('sounds/noise_white.wav'),
  pink('sounds/noise_pink.wav'),
  brown('sounds/noise_brown.wav'),
  waves('sounds/noise_waves.wav');

  const FocusSound(this.asset);

  /// Asset path relative to `assets/`, as `AssetSource` expects. Null for
  /// [none].
  final String? asset;

  static FocusSound fromName(String? name) => FocusSound.values.firstWhere(
    (s) => s.name == name,
    orElse: () => FocusSound.none,
  );
}
