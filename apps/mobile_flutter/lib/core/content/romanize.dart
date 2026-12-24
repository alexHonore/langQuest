/// Russian letters read in Latin ones, for a name or a sign the course gives no reading for.
library;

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
