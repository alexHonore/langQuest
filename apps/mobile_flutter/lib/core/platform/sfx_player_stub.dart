/// Plays the bundled asset [asset].
typedef SfxPlayer = void Function(String asset);

/// No interface sounds on this platform.
SfxPlayer? get sfxPlayer => null;
