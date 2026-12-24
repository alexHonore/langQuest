part of 'journal.dart';

typedef _Task = (String, String, String, String, String);
const _work = <_Task>[
  ('Au café', 'Два чая, пожалуйста.', 'Deux thés, s’il vous plaît.', 'Deux thés', 'Deux cafés'),
  ('À la consigne', 'Оставьте чемодан в третьей ячейке.', 'Déposez la valise dans le troisième casier.', 'Casier 3', 'Casier 13'),
  ('En gare', 'Отправление перенесли с девяти на половину десятого.', 'Le départ de 9 h a été repoussé à 9 h 30.', 'Départ à 9 h 30', 'Départ à 10 h 30'),
  (
    'Au guichet',
    'Не могли бы вы обменять билет, сохранив место у окна?',
    'Pourriez-vous échanger le billet en gardant une place côté fenêtre ?',
    'Предложить место у окна',
    'Забронировать место у прохода',
  ),
  (
    'Chef de quai',
    'Если бы багаж не задержали, мы бы успели на пересадку.',
    'Sans le retard des bagages, on aurait eu la correspondance.',
    'Предложить другой поезд',
    'Подтвердить, что они успели',
  ),
];
const encounters = <_Task>[
  ('Un gant perdu', 'Вы не видели красную перчатку?', 'Vous n’avez pas vu un gant rouge ?', 'Вот ваша перчатка!', 'Вот ваш шарф!'),
  ('Panne de tram', 'Трамвай не ходит. Где метро?', 'Le tram est à l’arrêt. Où est le métro ?', 'Вход за углом.', 'Билет стоит сто рублей.'),
  ('Averse soudaine', 'Можно под ваш зонт?', 'Je peux m’abriter sous votre parapluie ?', 'Конечно, идите сюда!', 'Уже полдень.'),
  ('Une passante pressée', 'Извините, который час?', 'Excusez-moi, quelle heure est-il ?', 'Почти три.', 'Три рубля.'),
  ('Un colis fragile', 'Поможете донести коробку?', 'Vous m’aiderez à porter ce carton ?', 'Давайте помогу!', 'Да, почта открыта.'),
  ('Une petite monnaie', 'Разменяете сто рублей?', 'Vous avez la monnaie sur cent roubles ?', 'Да, вот две по пятьдесят.', 'На вокзале в пять.'),
];

extension _Services on _Journal {
  Widget task(_Task t, VoidCallback success) => box([
    title(t.$1, size: 18),
    prompt(t.$2, t.$3),
    for (final answer in swap ? [t.$4, t.$5] : [t.$5, t.$4])
      action(answer, () {
        if (answer != t.$4) {
          gloss = true;
          retry('Écoutez à nouveau ou aidez-vous de la traduction.');
          return;
        }
        success();
      }, soft: true),
  ]);
  List<Widget> service(StreetShop shop) {
    if (shop == StreetShop.bank) {
      return [
        hero('БАНК · Place Iskra', '${b.savings} ₽ de côté', '${b.balance} ₽ disponibles en poche. Les dépôts restent sur cet appareil.'),
        for (final deposit in [true, false]) ...[
          title(deposit ? 'Внести · Déposer' : 'Снять · Retirer', size: 17),
          Wrap(
            spacing: 8,
            children: [
              for (final value in {50, 100, if ((deposit ? b.balance : b.savings) > 0) deposit ? b.balance : b.savings})
                FilledButton.tonal(
                  onPressed: (deposit ? b.balance : b.savings) < value
                      ? null
                      : () {
                          if (b.transfer(deposit ? value : -value)) refresh('$value ₽ ${deposit ? 'déposés' : 'retirés'}');
                        },
                  child: Text('$value ₽'),
                ),
            ],
          ),
        ],
      ];
    }
    if (shop == StreetShop.work) {
      return [
        cap('РАБОТА · ${b.progress}'),
        if (part == 0) ...[
          desc('Un service par poste et par jour. Revenez demain pour un nouveau service.'),
          for (final (i, t) in _work.indexed)
            line(
              t.$1,
              i > b.band
                  ? Icons.lock_outline
                  : b.jobs[i + 1] == b.day
                  ? Icons.check_circle
                  : Icons.work_outline,
              i > b.band || b.jobs[i + 1] == b.day
                  ? null
                  : () {
                      part = 1;
                      variant = i;
                      gloss = false;
                      swap = rng.nextBool();
                      refresh();
                    },
              sub:
                  '${bands[i]} · ${i > b.band
                      ? "Niveau requis"
                      : b.jobs[i + 1] == b.day
                      ? "Service terminé"
                      : "+\u2009${b.pay(i)} ₽"}',
              color: i > b.band ? _text : _teal,
            ),
        ] else ...[
          task(_work[variant], () {
            if (b.finishJob(variant)) open(Panel.service, feedback: 'Service terminé · +${b.pay(variant)} ₽');
          }),
          action('Tous les postes', () => open(Panel.service), soft: true),
        ],
      ];
    }
    return [
      cap('${shop.sign} · Marché de l’Horloge'),
      for (final i in vendors.keys.where((id) => vendors[id] == shop))
        box([
          Icon([Icons.checkroom, Icons.sports_baseball, Icons.backpack, Icons.theater_comedy][i - 2], size: 46, color: _main),
          title(perks[i], size: 18),
          if (b.collection.contains(i) && equipped(i))
            // Already worn: say so. The button used to offer it again.
            gain('Équipé', Icons.check_circle, const Color(0xffdef8ed), const Color(0xff075947))
          else if (b.collection.contains(i))
            action('Équiper', () => equip(i), icon: Icons.checkroom)
          else if (b.balance < prices[i])
            desc('Prix ${prices[i]} ₽ · Il manque ${prices[i] - b.balance} ₽')
          else
            action('Acheter et équiper · ${prices[i]} ₽', () {
              if (b.purchase(shop, i)) equip(i);
            }, icon: Icons.shopping_bag_outlined),
        ]),
    ];
  }

  List<Widget> inbox() {
    final event = b.surprise;
    // Keep only the latest completed story from each contact, newest first.
    final messages = <Neighbor, Adventure>{};
    for (final id in b.done.toList().reversed) {
      final a = adventures[id - 1];
      messages.putIfAbsent(a.who, () => a);
    }
    return [
      if (event != null && event >= 0 && event < encounters.length) ...[
        cap('Imprévu · +45 ₽'),
        task(encounters[event], () {
          b.closeInvite(solved: true);
          refresh('Merci pour votre aide ! +45 ₽');
        }),
        action('Passer cette fois', () {
          b.closeInvite(solved: false);
          refresh();
        }, soft: true),
      ],
      title('Invitations', size: 18),
      for (final z in cityGrid.where((z) => b.placeLock(z) == null && b.festival(z) && !b.events.contains(z)))
        line(
          eventTitles[z],
          Icons.celebration_outlined,
          () => go(z, to: eventHosts[z], open: Panel.activity),
          sub: '${eventHosts[z].label} · ${zones[z]} · +45 ₽',
        ),
      if (!b.atEvent) desc('Les fêtes changent chaque jour et tous les quartiers s’animent le soir.'),
      title('Messages', size: 18),
      box([
        cap('Agence pour l’emploi · Gare centrale'),
        desc(
          'Passez au guichet à gauche de la gare. '
          '${b.band == 0 ? 'Un poste est accessible' : '${b.band + 1} postes sont accessibles'} à votre niveau.',
        ),
      ]),
      box([cap('Banque · Place Iskra'), desc('Votre épargne est de ${b.savings} ₽. Retrouvez-nous sur la droite de la place.')]),
      for (final MapEntry(key: n, value: a) in messages.entries)
        line(
          n.label,
          Icons.mail_outline,
          () => go(n.district, to: n, open: Panel.activity),
          sub: '« ${a.title} » · ${b.friendship(n)}\n${n.profile.answer}\n${n.profile.translation} · ${zones[n.district]}',
        ),
    ];
  }
}
