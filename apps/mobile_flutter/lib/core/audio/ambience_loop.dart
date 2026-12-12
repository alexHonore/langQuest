/// A place's ambience playing in a loop (`ambience.dart`).
abstract class AmbienceLoop {
  /// Moves smoothly to [volume] (0–1, of the file's own level) over [over]: at 0 the loop pauses, above 0 it plays on
  /// from where it paused. Where a volume cannot be set (iOS), only the pause is heard.
  void fadeTo(double volume, {Duration over = const Duration(milliseconds: 600)});

  /// Fades out and lets the loop go.
  void dispose();
}

/// Starts the bundled loop [asset], silent until [AmbienceLoop.fadeTo].
typedef AmbienceLoopFactory = AmbienceLoop Function(String asset);
