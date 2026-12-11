/// Plays the bundled asset [asset] at [volume] (0–1).
typedef SfxPlayer = void Function(String asset, double volume);

/// No interface sounds outside the browser in this build.
SfxPlayer? get sfxPlayer => null;
