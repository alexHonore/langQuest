import '../../../core/content/script_display.dart';

export '../../../core/content/script_display.dart' show ScriptDisplay;

/// How the city writes Russian. It follows the choice made for the course in
/// the app (Réglages › Affichage): Cyrillic, Latin letters, or both with one
/// leading. The city has no switch of its own.

const _lower = 'абвгдеёжзийклмнопрстуфхцчшщъыьэюя';
const _upper = 'АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ';
const _latin = [
  'a', 'b', 'v', 'g', 'd', 'e', 'yo', 'zh', 'z', 'i', 'y', 'k', 'l', 'm', 'n', 'o', 'p', 'r', 's', 't', 'u', //
  'f', 'kh', 'ts', 'ch', 'sh', 'shch', '', 'y', '', 'e', 'yu', 'ya',
];

// After one of these, and at the start of a word, « е » is heard « ye ».
const _beforeYe = 'аеёиоуыэюяъь';

bool _isUpper(String c) => c.isNotEmpty && _upper.contains(c);
bool _isCyrillic(String c) => c.isNotEmpty && (_lower.contains(c) || _upper.contains(c));

/// Whether [text] has a Russian letter.
bool hasCyrillic(String text) => text.split('').any(_isCyrillic);

/// [text] with its Russian letters in Latin ones, the way the course writes
/// them: « Доброе утро! » gives « Dobroye utro! » and « КАФЕ » gives « KAFE ».
/// Everything else (French, figures, punctuation) is left as it is.
String romanize(String text) {
  final chars = text.split('');
  final out = StringBuffer();
  for (var i = 0; i < chars.length; i++) {
    final c = chars[i];
    final upper = _isUpper(c);
    final at = upper ? _upper.indexOf(c) : _lower.indexOf(c);
    if (at < 0) {
      out.write(c);
      continue;
    }
    final before = i == 0 ? '' : chars[i - 1].toLowerCase();
    var latin = _latin[at];
    if (latin == 'e' && _lower[at] == 'е' && (!_isCyrillic(before) || _beforeYe.contains(before))) latin = 'ye';
    if (!upper || latin.isEmpty) {
      out.write(latin);
      continue;
    }
    // « ШЛЯПЫ » is « SHLYAPY », but « Шляпы » is « Shlyapy ».
    final next = i + 1 < chars.length ? chars[i + 1] : '';
    final shout = _isUpper(next) || (!_isCyrillic(next) && i > 0 && _isUpper(chars[i - 1]));
    out.write(shout ? latin.toUpperCase() : latin[0].toUpperCase() + latin.substring(1));
  }
  return out.toString();
}

/// The same reading letter for letter, without « ye »: what a learner may
/// type (« dobroe utro »). Only compared with an answer, never shown.
String plainLatin(String text) => text.toLowerCase().split('').map((c) {
  final at = _lower.indexOf(c);
  return at < 0 ? c : _latin[at];
}).join();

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
