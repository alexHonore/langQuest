/// How the city writes Russian. It follows the choice made for the course in
/// the app (Réglages › Affichage): Cyrillic, Latin letters, or both with one
/// leading. The city has no switch of its own.
library;

import '../../../core/content/romanize.dart';
import '../../../core/content/script_display.dart';

export '../../../core/content/romanize.dart';
export '../../../core/content/script_display.dart' show ScriptDisplay;

/// A Russian line written as [display] says: the text that leads, and the one
/// under it (null: nothing under it). [latin] is the reading the course gives
/// for the line; without one it is worked out from the letters.
({String lead, String? under}) cityLine(ScriptDisplay display, String ru, [String latin = '']) {
  if (!hasCyrillic(ru)) return (lead: ru, under: null);
  final written = writtenAs(display, ru, latin.isEmpty ? romanize(ru) : latin);
  return (lead: written.lead, under: written.under == written.lead ? null : written.under);
}

/// A label that has room for one line (a button, a tile, a shop sign, a
/// sentence with its French after it): written in the letters that lead.
String cityLabel(ScriptDisplay display, String text) => display.latinLeads ? romanize(text) : text;
