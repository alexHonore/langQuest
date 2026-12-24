part of 'journal.dart';

/// Each free encounter has an authored Russian action and a French outcome.
/// Values in a pair are both valid. They express a preference, not a test.
const _activities = [
  ['Комедия', 'Une comédie à l’affiche', 'Детектив', 'Un polar à l’affiche'],
  ['К пруду', 'Le tram s’arrête aux étangs', 'На вокзал', 'Le tram arrive à la gare'],
  ['Через рынок', 'Par les arcades du marché', 'Через парк', 'Par le parc'],
  ['Джаз', 'Vera passe du jazz', 'Вальс', 'Une valse à la radio'],
  ['Быстрее', 'Misha accélère le rythme', 'Медленнее', 'Misha ralentit'],
  ['Дай лапу!', 'Ryzhik donne la patte', 'Апорт!', 'Ryzhik rapporte la balle'],
  ['Чай', 'Dima retient votre thé habituel', 'Кофе', 'Dima retient votre café habituel'],
  ['У воды', 'Portrait au bord du lac', 'У кафе', 'Portrait au café'],
  ['К мосту', 'En barque vers le pont', 'К острову', 'Escale sur l’île'],
  ['Астры', 'Un massif d’asters', 'Розы', 'Des roses pour le jardin'],
  ['Груша', 'Une poire juteuse', 'Слива', 'Une prune bien mûre'],
  ['С вишней', 'Brioche aux cerises', 'С сыром', 'Brioche au fromage'],
  ['Сначала почта', 'Le facteur reçoit son colis', 'Сначала кафе', 'La livraison arrive chez Dima'],
  ['Сказка', 'Жили-были… Il était une fois…', 'Детектив', 'Часы остановились. Les horloges se sont arrêtées.'],
  ['Полдень', 'Douze coups à midi', 'Полночь', 'Douze coups à minuit'],
  ['С лисой', 'Un croquis de renard', 'С китом', 'Un croquis de baleine'],
  ['Зелёная полоса', 'Bande verte sur le vélo', 'Синяя полоса', 'Bande bleue sur le vélo'],
  ['Бью влево', 'Tir à gauche', 'Бью вправо', 'Tir à droite'],
  ['Аптека', 'Pharmacie au fond du couloir', 'Приёмная', 'Accueil à droite'],
  ['Письмо', 'Votre lettre est dans la capsule', 'Фото', 'Votre photo est dans la capsule'],
  ['Лису!', 'Le renard', 'Кита!', 'La baleine'],
  ['Ку-ку!', 'Le robot fait coucou', 'Привет!', 'Le robot dit bonjour'],
  ['По часовой стрелке', 'Rotation horaire', 'Против часовой стрелки', 'Rotation inverse'],
  ['Эхо', 'Ajouter de l’écho', 'Хлопок', 'Enregistrer un claquement'],
  ['Дождь', 'Sous la pluie', 'Снег', 'Sous la neige'],
  ['В Москву', 'Retour sur la place Iskra', 'К реке', 'Direction la rivière'],
  ['Нарисуй мост', 'Artem dessine un pont', 'Нарисуй вокзал', 'Artem dessine la gare'],
  ['Ещё один час', 'Départ tardif accordé', 'Завтрак', 'Petit-déjeuner à huit heures'],
  ['Для Нины', 'Carte pour Nina', 'Для Ольги', 'Carte pour Olga'],
  ['Добавить перец', 'Viktor relève la soupe', 'Убрать соль', 'Viktor réduit le sel'],
  ['Я лиса', 'Vous jouez le renard', 'Я медведь', 'Vous jouez l’ours'],
  ['Синяя чашка', 'Une tasse bleue sur l’étagère', 'Красная ваза', 'Un vase rouge pour la fresque'],
  ['Синий и золотой', 'Un tissu bleu et or', 'Красный и белый', 'Un tissu rouge et blanc'],
  ['Красная птица', 'L’oiseau rouge chante plus fort', 'Синяя птица', 'Le bleu tient la note'],
  ['С усами', 'Portrait avec moustache', 'В очках', 'Portrait avec lunettes'],
  ['На коньках', 'Une glissade sur la glace', 'На роликах', 'Un tour en rollers'],
  ['Зелёная трасса', 'La voie verte', 'Красная трасса', 'La voie rouge'],
  ['Шаг влево', 'Un pas à gauche', 'Два шага вправо', 'Deux pas à droite'],
  ['Круг', 'Un tour du parc', 'Зигзаг', 'Un trajet en zigzag'],
  ['Гол!', 'But en direct !', 'Мимо!', 'Tir manqué !'],
  ['На закате', 'Croisière au coucher du soleil', 'Ночью', 'Sortie de nuit'],
  ['К башне', 'La tour dans le reflet', 'К мосту', 'La vue du pont'],
  ['С мятой', 'Thé à la menthe', 'С лимоном', 'Thé au citron'],
  ['Река', 'Le clapotis de la rivière', 'Причал', 'Le grincement du quai'],
  ['Цапля', 'Un héron sur la rive', 'Утка', 'Un canard sur l’eau'],
];

extension _Life on _Journal {
  // One gift a day from each resident ([CityBook.gift]). [first] names a
  // reward for something made, which the daily choice must not use up.
  void reward(String memory, {int amount = 25, String first = 'gift'}) {
    final gift = b.gift(who, first);
    final festival = who == eventHosts[b.zone] && b.join(b.zone);
    final sum = (gift ? amount : 0) + (festival ? 45 : 0);
    b.memo['visit${who.slot}'] = memory;
    if (gift || festival) {
      b.earn(who, sum);
    } else {
      b.save();
    }
    refresh('$memory${sum > 0 ? ' · +$sum ₽' : ''}${festival ? ' · Souvenir de fête !' : ''}');
  }

  /// Whether the festival of this district is on, here, and not joined yet.
  bool get party => b.atEvent && who == eventHosts[b.zone] && !b.events.contains(b.zone);

  // Joining used to depend on the host's own activity ending in a gift.
  // Inga's only did by drawing again, which erased the postcard, and
  // Marina's never did once the postcard was made.
  void celebrate() {
    if (who != eventHosts[b.zone] || !b.join(b.zone)) return;
    b.earn(who, 45);
    refresh('${eventTitles[b.zone]} · +45 ₽ · Souvenir de fête !');
  }

  void chooseAnimal(String key) {
    // The same animal again keeps the embroidery and the night postcard.
    if (b.animal != key) {
      b.memo.remove('sewn');
      b.memo.remove('sky');
    }
    b.memo['animal'] = key;
    part = 1;
    reward(key == 'fox' ? 'Ma constellation du renard' : 'Ma constellation de la baleine');
  }

  void stitch(String id) {
    b.memo['sewn'] = id;
    b.collection.add(id == 'fox' ? 0 : 1);
    equip(id == 'fox' ? 0 : 1);
    part = 2;
    reward('Готово! Votre sac est brodé.', first: 'made');
  }

  void skyAnswer(String word, {bool assisted = false}) {
    final text = spokenWords(word);
    final fox = b.animal == 'fox';
    final nominative = fox ? ['лиса', 'lisa', 'lissa', 'renard'] : ['кит', 'kit', 'baleine'];
    final basic = nominative.contains(text);
    if (!basic && !(fox ? ['лису', 'lisu', 'lisou', 'lissou'] : ['кита', 'kita']).contains(text)) {
      part = 1;
      retry('Marina hésite. Pensez au dessin d’Inga.');
      return;
    }
    b.memo['sky'] = b.animal;
    b.memo['nightPatch'] = b.patch.isEmpty ? b.animal : b.patch;
    b.memo['recallSky'] = basic
        ? 'Après « ищем », on dit « ${b.skyName.toLowerCase()} ».'
        : part > 0 || assisted
        ? 'Mot retrouvé avec aide'
        : 'Mot retrouvé sans indice';
    part = 3;
    FocusManager.instance.primaryFocus?.unfocus();
    reward('Carte postale de nuit', amount: 55, first: 'made');
  }

  List<Widget> stars() {
    if (who == Neighbor.inga) {
      if (part == 1) {
        return [
          _Sky(b.animal),
          title(b.animal == 'fox' ? 'Это лиса. · C’est un renard.' : 'Это кит. · C’est une baleine.'),
          prompt(b.animal == 'fox' ? 'Я вижу лису.' : 'Я вижу кита.', b.animal == 'fox' ? 'Je vois le renard.' : 'Je vois la baleine.', reveal: true),
          action('Montrer ma carte à Zoya', () => go(3, to: Neighbor.zoya, open: Panel.activity)),
          action('Continuer ma balade', back, soft: true),
        ];
      }
      return [
        prompt('Кого нарисуем?', 'Quel animal va-t-on dessiner ?'),
        for (final k in ['fox', 'whale'])
          line(
            k == 'fox' ? 'Лису!' : 'Кита!',
            Icons.star,
            () => chooseAnimal(k),
            sub: k == 'fox' ? 'Le renard' : 'La baleine',
            trailing: Image.asset('assets/games/$k.webp', width: 50),
          ),
        for (final k in ['fox', 'whale'])
          action(
            k == 'fox' ? 'Dire « Лису! »' : 'Dire « Кита! »',
            () => go(b.zone, to: who, practice: cityPhrase(k == 'fox' ? 'Лису!' : 'Кита!', k == 'fox' ? 'Le renard !' : 'La baleine !')),
            icon: Icons.mic,
            soft: true,
          ),
        if (b.animal.isNotEmpty)
          action('Revoir ma carte', () {
            part = 1;
            refresh();
          }, soft: true),
      ];
    }
    if (who == Neighbor.zoya) {
      if (part == 2) {
        return [
          Image.asset('assets/games/${b.patch}.webp', height: 92),
          title('Votre nouveau sac vous attend !', size: 18),
          action('Aller au quai de Marina', () => go(8, to: Neighbor.marina, open: Panel.activity)),
          action('Voir mon sac dans la rue', () => go(3), soft: true),
        ];
      }
      if (part == 1) {
        return [
          title('Un autre motif ?', size: 18),
          desc('Vous pouvez garder votre idée ou reprendre le dessin de la carte.'),
          action('Garder mon choix', () => stitch(b.animal == 'fox' ? 'whale' : 'fox')),
          action('Le dessin de ma carte', () => stitch(b.animal), soft: true),
        ];
      }
      return [
        prompt('Кого вышить на рюкзаке?', 'Qui dois-je broder sur ton sac ?'),
        desc('Demandez le motif de votre carte.'),
        for (final k in ['whale', 'fox'])
          action(k == 'fox' ? 'Лису, пожалуйста.' : 'Кита, пожалуйста.', () {
            if (k == b.animal) {
              stitch(k);
            } else {
              part = 1;
              refresh();
            }
          }, soft: true),
        action(
          'Demander le motif à voix haute',
          () => go(
            b.zone,
            to: who,
            practice: cityPhrase('${b.skyName}, пожалуйста.', b.animal == 'fox' ? 'Le renard, s’il vous plaît.' : 'La baleine, s’il vous plaît.'),
          ),
          icon: Icons.mic,
        ),
        if (gloss) _Sky(b.animal),
      ];
    }
    if (part == 3 || b.memo['sky'] == b.animal && b.memo['nightPatch'] != null) {
      return [
        _Sky(b.animal, river: true, patch: b.memo['nightPatch']),
        title(b.animal == 'fox' ? 'Вон она, над мостом!' : 'Вон он, над мостом!'),
        desc(b.memo['recallSky'] ?? ''),
        action('Retour au quai', () => go(8)),
      ];
    }
    return [
      prompt('Кого ищем на небе?', 'Quel animal cherche-t-on dans le ciel ?'),
      desc('Nommez l’animal de votre carte du ciel.'),
      field('Cyrillique ou lettres latines', done: () => skyAnswer(input.text)),
      Wrap(
        spacing: 6,
        children: [
          // The letter keys write in the letters the learner reads.
          for (final c in 'киуслат'.split('').map(w))
            OutlinedButton(
              onPressed: () {
                input.text += c;
              },
              child: Text(c.toUpperCase()),
            ),
          IconButton(onPressed: input.clear, icon: const Icon(Icons.backspace_outlined)),
        ],
      ),
      action('Répondre', () => skyAnswer(input.text)),
      action(
        'Répondre à voix haute',
        () => go(b.zone, to: who, practice: cityPhrase('${b.skyName}!', 'Nommez l’animal de votre carte.')),
        icon: Icons.mic,
        soft: true,
      ),
      if (part == 0)
        action(
          'Indice',
          () {
            part = 1;
            refresh();
          },
          soft: true,
          icon: Icons.lightbulb_outline,
        )
      else if (part == 1)
        action('${b.skyName[0]} _ _ _ · Voir le mot', () {
          part = 2;
          refresh();
        }, soft: true)
      else
        action('Dire « ${b.skyName} »', () => skyAnswer(b.skyName, assisted: true), soft: true),
    ];
  }

  void chooseLeisure(int i) {
    final choice = _activities[who.slot][i * 2 + 1];
    if (who == Neighbor.rita && !b.buy(30)) {
      retry('Il vous manque quelques roubles.');
      return;
    }
    if (who == Neighbor.dima) b.memo['drink'] = i == 0 ? 'tea' : 'coffee';
    if (who == Neighbor.alina) b.memo['photo'] = choice;
    if (who == Neighbor.lev) b.memo['poster'] = choice;
    if (who == Neighbor.vera) b.memo['radio'] = choice;
    if (who == Neighbor.yuri) {
      b.memo['tile'] = choice;
      // One more creation on show a day, like the gift.
      if (!b.gifted(who)) b.decor++;
    }
    reward(
      choice,
      amount: who == Neighbor.rita
          ? 0
          : who == Neighbor.yuri || who == Neighbor.misha
          ? 50
          : 25,
    );
    final ride = switch (who) {
      Neighbor.timur => i == 0 ? 1 : 5,
      Neighbor.katya => i == 0 ? 0 : 8,
      Neighbor.dmitri => i == 0 ? 2 : 7,
      Neighbor.karim => i == 0 ? 5 : 1,
      Neighbor.bella => 5,
      Neighbor.boris => 8,
      _ => null,
    };
    if (ride == null) return;
    // These choices travel straight away. Carry the outcome to the street
    // unless the destination is locked and the sheet stays open.
    final outcome = message;
    if (b.placeLock(ride) == null) widget.announce?.call(outcome);
    go(ride);
  }

  List<Widget> activity() => [
    if (party) action('${eventTitles[b.zone]} · +45 ₽', celebrate, icon: Icons.celebration),
    ...pastime(),
  ];

  List<Widget> pastime() {
    if (who == Neighbor.inga || who == Neighbor.zoya && b.animal.isNotEmpty || who == Neighbor.marina && b.memo['sewn'] != null) return stars();
    if (who == Neighbor.alina && world.portrait != null && world.zone == 1) return photography();
    if (who == Neighbor.misha || who == Neighbor.grisha) return jam();
    final options = _activities[who.slot];
    if (who == Neighbor.olga) {
      return [
        cap('Ryzhik écoute…'),
        desc('Choisissez une expression et regardez sa réaction dans la rue.'),
        for (final (j, k) in ['paw', 'jump', 'fetch'].indexed)
          line(
            ['Дай лапу!', 'Прыгай!', 'Апорт!'][j],
            Icons.pets,
            () {
              world.trick = k;
              world.trickStart = world.time;
              reward(['Une patte amicale', 'Un saut de joie', 'La balle rouge'][j]);
              // The sheet closes at once: say the reward on the street.
              widget.announce?.call(message);
              back();
            },
            sub: ['Donne la patte !', 'Saute !', 'Va chercher !'][j],
            trailing: IconButton(
              tooltip: 'Prononcer cet ordre',
              icon: const Icon(Icons.mic),
              onPressed: () =>
                  go(b.zone, to: who, practice: cityPhrase(['Дай лапу!', 'Прыгай!', 'Апорт!'][j], ['Donne la patte !', 'Saute !', 'Va chercher !'][j])),
            ),
          ),
      ];
    }
    return [
      cap('${who.label} · ${who.profile.job}'),
      prompt(who.profile.ru, who.profile.fr),
      if (who == Neighbor.zoya)
        action(
          'Créer ma carte avec Inga',
          () => go(4, to: Neighbor.inga, open: Panel.activity),
          icon: Icons.auto_awesome,
        ),
      if (who == Neighbor.marina)
        action(
          'Inventer une constellation',
          () => go(4, to: Neighbor.inga, open: Panel.activity),
          icon: Icons.star,
        ),
      if (who == Neighbor.vera && b.memo['jingle'] != null) action('Passer mon morceau à la radio', () => playSong(b.memo['jingle']!), icon: Icons.radio),
      if (who == Neighbor.lada && b.memo['foxLine'] != null) box([title('Vous vous souvenez de notre renard ?', size: 16), desc(b.memo['foxLine']!)]),
      if (who == Neighbor.lada && b.animal.isNotEmpty) ...[
        prompt('Кого нарисуем?', 'Quel animal dessiner sur le décor ?'),
        for (final key in ['whale', 'fox'])
          action(key == 'fox' ? 'Лису!' : 'Кита!', () {
            if (b.animal == key) {
              reward('Le décor reprend votre constellation !');
            } else {
              gloss = true;
              retry('Quel animal Inga avait-elle dessiné ?');
            }
          }, soft: true),
      ],
      if (who == Neighbor.dima && b.memo['drink'] != null)
        desc(b.memo['drink'] == 'tea' ? 'Dima se souvient de votre thé.' : 'Dima se souvient de votre café.'),
      if (who == Neighbor.rita && b.memo['cake'] != null) desc(b.memo['cake']!),
      if (who == Neighbor.rita) desc('Une brioche · 30 ₽'),
      if (who == Neighbor.rita && b.memo['visit11'] != null) desc('Comme la dernière fois ? ${b.memo['visit11']}'),
      for (final j in [0, 1]) line(options[2 * j], Icons.chat_bubble_outline, () => chooseLeisure(j), sub: gloss || guided ? options[2 * j + 1] : null),
      if (who == Neighbor.yuri) desc('${count(b.decor, 'création')} ${b.decor > 1 ? 'exposées' : 'exposée'} à la foire.'),
      if (who == Neighbor.rita && b.memo['credit'] != null) desc(b.memo['credit']!),
      if (who == Neighbor.lev && b.memo['ending'] != null) desc('Séance du soir · ${b.memo['ending']}'),
      if (partners.contains(who))
        action('Mon projet avec ${who.label}', () {
          focus = partners.indexOf(who);
          open(Panel.projects);
        }, soft: true),
      action(
        'Essayer à voix haute',
        () => go(b.zone, to: who, practice: cityPhrase(who.profile.ru, who.profile.fr)),
        soft: true,
        icon: Icons.mic,
      ),
    ];
  }
}

class _Sky extends StatelessWidget {
  const _Sky(this.id, {this.river = false, this.patch});
  final String id;
  final bool river;
  final String? patch;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(17),
    child: AspectRatio(
      aspectRatio: river ? 1.1 : 1.92,
      child: ColoredBox(
        color: _night,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (river) Image.asset('assets/games/river${patch == 'whale' ? 'whale' : 'fox'}.webp', fit: BoxFit.cover),
            Align(
              alignment: Alignment(0, river ? -.83 : 0),
              child: FractionallySizedBox(
                widthFactor: .76,
                heightFactor: river ? 0.46 : .9,
                child: TweenAnimationBuilder<double>(
                  duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 1200),
                  tween: Tween(begin: 0, end: 1),
                  builder: (_, v, _) => CustomPaint(painter: _Constellation(id == 'fox', v)),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Constellation extends CustomPainter {
  _Constellation(this.fox, this.progress);
  final bool fox;
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xffffdb84)
      ..strokeWidth = 1.6;
    const f = [36, 16, 87, 39, 121, 39, 172, 16, 160, 69, 177, 91, 135, 110, 104, 135, 73, 110, 31, 91, 48, 69, 36, 16, 74, 79, 104, 113, 134, 79, 172, 16];
    const w = [
      25,
      88,
      36,
      67,
      67,
      55,
      102,
      60,
      136,
      81,
      154,
      76,
      141,
      64,
      136,
      45,
      156,
      50,
      166,
      62,
      176,
      47,
      196,
      43,
      192,
      63,
      174,
      76,
      156,
      107,
      122,
      122,
      77,
      128,
      42,
      116,
      25,
      88,
      52,
      101,
      95,
      108,
      112,
      101,
      124,
      92,
    ];
    final v = fox ? f : w;
    Offset point(int j) => Offset(v[j] * size.width / 210, v[j + 1] * size.height / 146);
    for (int i = 0; i + 1 < v.length * progress; i += 2) {
      if (i > 0) canvas.drawLine(point(i - 2), point(i), p);
      canvas.drawCircle(point(i), i % 6 == 0 ? 3.1 : 2.2, p);
    }
  }

  @override
  bool shouldRepaint(_Constellation old) => old.progress != progress || old.fox != fox;
}
