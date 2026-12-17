part of 'dialogue.dart';

// Two concrete words for each job, in resident slot order. A bundled word
// recording takes precedence. Other entries are exact public Moscow cues.
const _firstWords = <(String, String, String, String)>[
  ('Комедия', 'Comédie', 'Детектив', 'Polar'),
  ('Билет', 'Billet', 'Вокзал', 'Gare'),
  ('налево', 'À gauche', 'направо', 'À droite'),
  ('Джаз', 'Jazz', 'Вальс', 'Valse'),
  ('Быстрее', 'Plus vite', 'Медленнее', 'Plus lentement'),
  ('Привет!', 'Salut !', 'пока', 'À plus !'),
  ('Чай', 'Thé', 'Капучино', 'Cappuccino'),
  ('Фото', 'Photo', 'Светло', 'Il fait clair'),
  ('Река', 'Rivière', 'Причал', 'Quai'),
  ('Розы', 'Roses', 'Астры', 'Asters'),
  ('Яблоки', 'Pommes', 'Груша', 'Poire'),
  ('Слива', 'Prune', 'Яблоки', 'Pommes'),
  ('Посылку', 'Un colis', 'Письмо', 'Lettre'),
  ('Сказка', 'Conte', 'Детектив', 'Polar'),
  ('Полдень', 'Midi', 'Полночь', 'Minuit'),
  ('лиса', 'Renard', 'кит', 'Baleine'),
  ('красный', 'Rouge', 'зелёный', 'Vert'),
  ('влево', 'Vers la gauche', 'вправо', 'Vers la droite'),
  ('Аптека', 'Pharmacie', 'Приёмная', 'Accueil'),
  ('Письмо', 'Lettre', 'Фото', 'Photo'),
  ('Ночью', 'La nuit', 'Вечером', 'Le soir'),
  ('прямо', 'Tout droit', 'налево', 'À gauche'),
  ('тихо', 'Doucement', 'громко', 'Fort'),
  ('Эхо', 'Écho', 'Хлопок', 'Claquement'),
  ('Снег', 'Neige', 'Дождь', 'Pluie'),
  ('Вокзал', 'Gare', 'Билет', 'Billet'),
  ('Чемодан', 'Valise', 'Туда', 'Là-bas'),
  ('Завтрак', 'Petit-déjeuner', 'Завтра', 'Demain'),
  ('Письмо', 'Lettre', 'Отправить', 'Envoyer'),
  ('Столик', 'Table', 'Чай', 'Thé'),
  ('Сказка', 'Conte', 'лиса', 'Renard'),
  ('Чайник', 'Théière', 'Чай', 'Thé'),
  ('синий', 'Bleu', 'жёлтый', 'Jaune'),
  ('Большой', 'Grand', 'Маленький', 'Petit'),
  ('лиса', 'Renard', 'Утка', 'Canard'),
  ('прыжок', 'Saut', 'Круг', 'Cercle'),
  ('вверх', 'En haut', 'вниз', 'En bas'),
  ('влево', 'Vers la gauche', 'вправо', 'Vers la droite'),
  ('Круг', 'Tour', 'Зигзаг', 'Zigzag'),
  ('Гол!', 'But !', 'Мимо!', 'Raté !'),
  ('Река', 'Rivière', 'Ночью', 'La nuit'),
  ('Здесь', 'Ici', 'Туда', 'Là-bas'),
  ('Чай', 'Thé', 'Кофе', 'Café'),
  ('Река', 'Rivière', 'Эхо', 'Écho'),
  ('Утка', 'Canard', 'Цапля', 'Héron'),
];

const _recorded = {
  'Билет',
  'Вокзал',
  'налево',
  'направо',
  'Чай',
  'Капучино',
  'Светло',
  'Яблоки',
  'Посылку',
  'красный',
  'зелёный',
  'Вечером',
  'Чемодан',
  'Туда',
  'Завтра',
  'Отправить',
  'Столик',
  'Чайник',
  'синий',
  'жёлтый',
  'Большой',
  'Маленький',
  'вверх',
  'вниз',
  'Здесь',
  'Пожалуйста',
};

Phrase _word(String ru, String fr) => Phrase(ru, romanize(ru), fr, word: _recorded.contains(ru) ? ru : null);

extension _Beginner on StreetDialogue {
  Exchange _shortTalk() {
    final (a, frA, b, frB) = _firstWords[person.slot];
    final first = _word(a, frA), second = _word(b, frB);
    final olga = person == Neighbor.olga, dima = person == Neighbor.dima;
    final please = _word('Пожалуйста', 'Je vous en prie');
    if (stage == 'end') {
      final closing = olga
          ? second
          : dima || level == 2
          ? please
          : StreetDialogue.thanks;
      return Exchange(closing, '', const []);
    }
    if (stage == 'start') {
      final next = olga
          ? 'meet'
          : dima
          ? 'size'
          : 'activity';
      final one = dima && usual == 'coffee' ? second : first;
      if (level == 1) {
        return Exchange(one, 'Répétez le mot.', [
          Reply(
            one,
            next,
            olga
                ? 'здравствуйте|zdravstvuyte'
                : dima
                ? '${one.ru} пожалуйста'
                : '',
          ),
        ]);
      }
      if (olga) {
        return Exchange(first, 'Saluez Olga.', [Reply(first, next), Reply(lines['greeting']!, next)]);
      }
      if (dima) {
        return Exchange(first, 'Choisissez une boisson.', [
          const Reply(StreetDialogue.chai, 'size', 'чай|chay'),
          const Reply(StreetDialogue.coffee, 'size', 'капучино|kapuchino'),
        ]);
      }
      return Exchange(first, 'Choisissez un mot.', [Reply(first, next), Reply(second, next)]);
    }
    if (olga) {
      return Exchange(second, 'Dites au revoir.', [Reply(second, 'end'), if (level == 2) Reply(lines['goodbye']!, 'end')]);
    }
    if (dima && stage == 'size' && level == 2) {
      final small = _word('Маленький', 'Petit');
      return Exchange(small, 'Choisissez la taille.', [Reply(small, 'serve'), Reply(_word('Большой', 'Grand'), 'serve')]);
    }
    if (dima || level == 2) {
      return Exchange(_word('Пожалуйста', 'Voilà !'), 'Dites merci.', [
        const Reply(StreetDialogue.thanks, 'end', 'большое спасибо'),
        if (level == 2)
          Reply(const Phrase('Большое спасибо!', 'Bolshoye spasibo!', 'Merci beaucoup !', id: 'russian_ch1:russian_cafe_order_drink:thanks'), 'end'),
      ]);
    }
    return Exchange(second, 'Répétez le mot.', [Reply(second, 'end')]);
  }
}
