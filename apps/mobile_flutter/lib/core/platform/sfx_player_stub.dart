/// Plays the bundled asset [asset].
typedef SfxPlayer = void Function(String asset);

/// No interface sounds outside the browser in this build.
SfxPlayer? get sfxPlayer => null;
