import 'game_logic.dart';
import 'abc_words.dart';

/// Recognize the written word, then recall it from the picture. Missed
/// prompts return once at the end, with the choices in a new order.
typedef AbcPrompt = ({int word, bool picture, bool retry});

class AbcRound {
  AbcRound(AbcTopic topic, int group, int seed) : this.forWords(topic.indices(group), seed);

  AbcRound.forWords(this.words, this.seed) {
    for (final picture in [false, true]) {
      for (final i in seededShuffle(words, '$seed/$picture')) {
        _questions.add((word: i, picture: picture, retry: false));
      }
    }
  }

  final int seed;
  final List<int> words;
  final _questions = <AbcPrompt>[];
  final _missed = <int>{};
  int _index = 0;
  int? picked;
  bool get done => _index == _questions.length;
  int get index => _index;
  int get length => _questions.length;
  int get score => words.length * 2 - _missed.length;
  AbcPrompt get current => _questions[_index];
  bool get correct => !done && picked == current.word;
  List<int> get choices => seededShuffle(words, '$seed/options/$_index');

  void choose(int i) {
    if (done || correct || !words.contains(i)) return;
    picked = i;
    if (!correct && !current.retry && _missed.add(_index)) {
      _questions.add((word: current.word, picture: current.picture, retry: true));
    }
  }

  void advance() {
    if (!correct) return;
    picked = null;
    _index++;
  }
}
