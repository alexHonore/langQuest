/// How the lines of a course whose script is not Latin (Cyrillic, Arabic, Chinese characters, kana, Hangul, …) are
/// written for the learner: in that script, in Latin letters (the course's romanization: pinyin, rōmaji, Arabizi, …),
/// or both, one leading and the other under it. Chosen per course, when the course starts and in Settings. Lines of a
/// Latin-script course, and lines without a romanization, are written as they are whatever the choice.
enum ScriptDisplay {
  /// The course's script, with the Latin letters under it (the default).
  nativeFirst,

  /// The Latin letters, with the course's script under them.
  latinFirst,

  /// The course's script alone.
  nativeOnly,

  /// The Latin letters alone.
  latinOnly;

  bool get showsNative => this != latinOnly;
  bool get showsLatin => this != nativeOnly;

  /// The Latin letters lead: written first, and larger.
  bool get latinLeads => this == latinFirst || this == latinOnly;

  static ScriptDisplay? byName(Object? name) => values.where((d) => d.name == name).firstOrNull;
}

/// Scripts that leave a space between words, written left to right: a learner who reads the course's script alone
/// builds its sentences from tiles in that script. (Chinese characters and kana have no spaces between words, and
/// right-to-left tiles are not laid out yet: those build from the Latin letters whatever the choice.)
const scriptsWithWordTiles = {'Cyrl', 'Grek', 'Deva', 'Kore', 'Hang'};

/// Whether a course written in [primaryScript] builds its sentences from tiles in that script for a learner who reads
/// it as [display] says (else from its Latin letters).
bool tilesInOwnScript(String primaryScript, ScriptDisplay display) => display == ScriptDisplay.nativeOnly && scriptsWithWordTiles.contains(primaryScript);

/// A line written as [display] says, from its [text] in the course's script and its [latin] letters (null or empty:
/// it has none, and is written as it is): the text that leads, and the one under it (null: nothing under it).
({String lead, String? under, bool latinLeads}) writtenAs(ScriptDisplay display, String text, String? latin) {
  if (latin == null || latin.isEmpty) return (lead: text, under: null, latinLeads: false);
  return switch (display) {
    ScriptDisplay.nativeFirst => (lead: text, under: latin, latinLeads: false),
    ScriptDisplay.latinFirst => (lead: latin, under: text, latinLeads: true),
    ScriptDisplay.nativeOnly => (lead: text, under: null, latinLeads: false),
    ScriptDisplay.latinOnly => (lead: latin, under: null, latinLeads: true),
  };
}
