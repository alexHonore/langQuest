part of 'journal.dart';

/// Story scenes with their own props or outcomes, played at the return visit.
/// Replaying a story can never replace an original decision.
extension _Scenes on _Journal {
  List<Widget>? encounter(Adventure a, VoidCallback next) {
    List<Widget> sequence(String heading, List<String> cues, List<String> answers, List<int> order, {String? help, VoidCallback? onSuccess}) {
      final j = picks.length;
      return [
        cap('${a.title} · ${j + 1}/${order.length}'),
        LinearProgressIndicator(value: j / order.length),
        title(heading, size: 18),
        box([title(cues[j % cues.length], size: 17), if (gloss && help != null) desc(help)]),
        for (final (i, s) in answers.indexed)
          action(
            s,
            () {
              if (i != order[j]) {
                gloss = true;
                b.assisted = true;
                retry('Regardez bien l’indice et réessayez.');
                return;
              }
              picks.add(i);
              if (picks.length == order.length) {
                if (!b.replay) onSuccess?.call();
                next();
              } else {
                gloss = false;
                refresh('Верно!');
              }
            },
            soft: true,
            icon: Icons.touch_app,
          ),
        if (help != null)
          TextButton(
            onPressed: () {
              gloss = true;
              b.assisted = true;
              refresh();
            },
            child: const Text('Indice'),
          ),
      ];
    }

    switch (a.id) {
      case 1:
        return sequence(
          'Cherchez la propriétaire du parapluie.',
          ['У неё рыжий берет и фотоаппарат.', 'Её зовут Алина. Передайте ей зонт.'],
          ['Ольга · 🐕', 'Алина · 📷', 'Соня · 🌷', 'Это ваш зонт?'],
          [1, 3],
          help: 'Une photographe au béret roux. Demandez si le parapluie lui appartient.',
        );
      case 9:
        return sequence(
          'Retrouvez le symbole sur les deux objets.',
          ['Фото · 🌳 ★ ☁    /    Зонт · ☂ ★', 'Какой это цвет? Белая звезда.'],
          ['Звезда ★', 'Облако ☁', 'Белый ⚪', 'Красный 🔴'],
          [0, 2],
          help: 'Une étoile blanche.',
        );
      case 11:
        return sequence(
          'Composez les plateaux du petit-déjeuner.',
          ['Дима · Мне чай без лимона.', 'Соня · А мне с лимоном!'],
          ['🍵 🍋   С лимоном', '☕   Кофе', '🍵   Без лимона'],
          [2, 0],
          help: '« без » signifie « sans », « с » signifie « avec ».',
        );
      case 17:
        return sequence(
          'Sous l’horloge, retrouvez la piste de Zoya.',
          ['Ищите синий зонт.', 'Вам нужна портниха.'],
          ['☂️   Красный', '☂️   Синий', 'Где работает Зоя?', 'Где вокзал?'],
          [1, 2],
          help: 'Cherchez le parapluie bleu, puis demandez où travaille Zoya.',
        );
      case 25:
        return sequence('Choisissez la bonne doublure.', ['Синий, как зонт.', 'Пришейте звезду.'], ['🌙', '🔵', '⭐', '🔴'], [
          1,
          2,
        ], help: 'Bleu, puis une étoile.');
      case 42:
        return sequence(
          'Servez trois clients. Attention au changement de table !',
          ['У окна · Мне чай с лимоном.', 'У двери · Я просила кофе, а не чай.', 'На террасе · Без лимона, пожалуйста!'],
          ['Чай без лимона', 'Кофе', 'Чай с лимоном'],
          [2, 1, 0],
          help: 'À la fenêtre, du thé au citron. À la porte, du café. En terrasse, du thé nature.',
        );
      case 47:
        return sequence(
          'Préparez la pâte.',
          ['Сначала добавьте муку, потом молоко.', 'Теперь молоко.', 'Перемешайте всё ложкой.'],
          ['🥛 Молоко', '🥄 Ложка', '🌾 Мука'],
          [2, 0, 1],
          help: 'Farine, lait, puis une cuillère pour mélanger.',
        );
      case 88:
        return sequence(
          'Sauvez la fête d’anniversaire.',
          ['Было восемь гостей. Теперь вдвое больше.', 'Аванс — половина от 800 рублей.', 'Вместо трёх часов — на два часа позже.'],
          ['8 порций', '16 порций', '400 ₽', '800 ₽', '15:00', '17:00'],
          [1, 2, 5],
          help: 'Doublez huit, avancez la moitié de 800 ₽ et décalez la livraison de deux heures.',
          onSuccess: () {
            b.memo['cake'] = '🎂 16 parts · 17 h';
          },
        );
      case 112:
        return sequence(
          'Présentez les inconnus l’un à l’autre.',
          ['Оля снимает портреты. А Иван любит фотографировать птиц.', 'Они согласны встретиться.'],
          ['Вас обоих интересует фотография.', 'У вас нет ничего общего.', 'Может, вместе сходим на выставку?'],
          [0, 2],
          help: 'Ils aiment la photo. Proposez une exposition.',
        );
      case 129:
        return sequence(
          'Répondez au public de la première.',
          ['А почему в фильме нет последней сцены?', 'Можно добавить наши воспоминания?'],
          ['Мы оставили финал открытым.', 'Да, расскажите вашу историю.', 'Фильм начнётся в восемь.'],
          [0, 1],
          help: 'Expliquez la fin ouverte, puis écoutez les témoignages.',
        );
      case 146:
        if (picks.length < 2) {
          final step = picks.length;
          return [
            cap('Deux lettres de famille'),
            box([desc('Илья · Я придумал тесто, но не название.'), desc('Антон · Я дал пирогу имя, а рецепт записала Рита.')]),
            title(step == 0 ? 'Кто придумал тесто?' : 'Кто придумал название?', size: 17),
            if (gloss) desc('Ilya a créé la pâte, Anton a choisi le nom et Rita a noté la recette.'),
            for (final (i, n) in ['Илья', 'Антон', 'Рита'].indexed)
              action(n, () {
                if (i == step) {
                  picks.add(i);
                  refresh();
                } else {
                  gloss = true;
                  b.assisted = true;
                  retry('Distinguez le nom et la recette.');
                }
              }, soft: true),
          ];
        }
        return [
          title('Signez ensemble l’emballage', size: 18),
          desc('Faites figurer les trois noms en russe.'),
          field('Илья, Антон и Рита', name: true),
          action('Imprimer', () {
            // In Cyrillic or in Latin letters: the three names, in any order.
            final names = spokenWords(input.text).split(' ');
            if (!['илья', 'антон', 'рита'].every((name) => names.any((typed) => saysRussian(typed, name)))) {
              retry('Pensez à Илья, Антон et Рита.');
              return;
            }
            if (!b.replay) b.memo['credit'] = 'Семейный рецепт · Илья, Антон и Рита';
            next();
          }, icon: Icons.print),
          action('Compléter avec le modèle', () {
            input.text = w('Илья, Антон и Рита');
            b.assisted = true;
            refresh();
          }, soft: true),
        ];
      case 193:
        return sequence(
          'Rallumez un ciel de mémoire.',
          ['Слева была самая яркая звезда.', 'Вторая — над ней.', 'Последняя — справа.'],
          ['←', '→', '↑'],
          [0, 2, 1],
          help: 'À gauche, au-dessus, à droite.',
          onSuccess: () {
            b.memo['sky'] ??= b.animal.isEmpty ? 'fox' : b.animal;
          },
        );
      case 233:
        return sequence(
          'Dirigez le chœur et les sons de la gare.',
          ['Сначала гул вокзала.', 'Добавьте хор.', 'Пусть голоса стихнут.'],
          ['Хор', 'Тише', 'Шум поездов'],
          [2, 0, 1],
          help: 'Commencez par les trains, ajoutez le chœur et baissez le volume.',
          onSuccess: () {
            // Only when the player has no tune of their own: this used to
            // replace the one composed with Misha or Grisha.
            if (b.memo['jingle'] == null) {
              b.memo['jingle'] = '410,190,190,330,450';
              b.memo['band'] = 'Le chœur de minuit';
            }
          },
        );
      case 265:
      case 273:
        return [
          title('La marionnette refuse sa réplique', size: 18),
          prompt('А с чего вы взяли, что я согласен?', 'Qu’est-ce qui vous fait croire que je suis d’accord ?'),
          desc('Donnez au renard une réplique que Lada retiendra.'),
          for (final text in ['Я сам решаю, как закончится сказка!', 'А теперь я расскажу свою версию.', 'Хватит слов, давайте танцевать!'])
            action(
              text,
              () {
                if (!b.replay) b.memo['foxLine'] = text;
                next();
              },
              soft: true,
              icon: Icons.theater_comedy,
            ),
        ];
      case 282:
        return sequence('Touchez les prises dans l’ordre.', ['Жёлтый, красный, зелёный.'], ['🟢', '🟡', '🔴', '🔵'], [
          1,
          2,
          0,
        ], help: 'Jaune, rouge puis vert.');
      case 313:
        return sequence(
          'Menez la finale sur la glace.',
          ['Два шага влево.', 'Ещё раз влево.', 'Теперь поворот.', 'Поклон зрителям.'],
          ['←', '→', '⟳', 'Салют зрителям'],
          [0, 0, 2, 3],
          help: 'Deux pas à gauche, un tour et un salut.',
        );
      case 353:
        return sequence(
          'Faites dialoguer les deux rives.',
          ['Правая сторона начинает.', 'Левая сторона отвечает.', 'Теперь обе вместе!'],
          ['Левый берег', 'Дуэт', 'Правый берег'],
          [2, 0, 1],
          help: 'Rive droite, rive gauche puis duo.',
          onSuccess: () {
            if (b.memo['jingle'] == null) {
              b.memo['jingle'] = '220,440,220,330,220,440';
              b.memo['band'] = 'La rivière en concert';
            }
          },
        );
    }
    return null;
  }
}
