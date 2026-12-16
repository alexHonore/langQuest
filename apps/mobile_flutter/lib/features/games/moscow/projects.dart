part of 'journal.dart';

extension _Commerce on _Journal {
  List<Widget> projects() {
    if (focus < 0) {
      return [
        hero(
          'Mon entreprise · ${b.balance} ₽',
          'Devenez propriétaire',
          'Gagnez des roubles en aidant les voisins, en participant aux fêtes ou en jouant des scènes. Vos boutiques restent ouvertes.',
        ),
        for (final (i, name) in b.signs.indexed)
          line(
            name,
            [Icons.coffee, Icons.palette, Icons.radio][i],
            () {
              focus = i;
              variant = 0;
              input.clear();
              refresh();
            },
            sub:
                '${zones[projectZones[i]]} · ${partners[i].label}\n${b.shops[i] == 0 ? 'Ouvrir pour 380 ₽' : '${projectStage[b.shops[i]]} · ${b.shifts[i + 1] ?? 0} commandes'}',
          ),
        desc('Chaque vente finance vos travaux. Pas de loyer, de dette ou de délai. Votre enseigne apparaît dans le quartier.'),
      ];
    }
    final j = focus, n = partners[j], level = b.shops[j], count = b.shifts[j + 1] ?? 0;
    final name = b.signs[j];
    if (b.zone != projectZones[j]) {
      return [
        hero(zones[projectZones[j]], name, '${n.label} vous attend sur place.'),
        action('Prendre le tram gratuit', () => go(projectZones[j], open: Panel.projects), icon: Icons.tram),
        action('Autres projets', () {
          focus = -1;
          refresh();
        }, soft: true),
      ];
    }
    final need = level * 2 - count;
    final order = b.order(j);
    final customer = Neighbor.values.where((v) => v.district == b.zone && v != n).toList()[count % 4];
    final gate = level < 3 ? projectCost[level] : 0;
    void invest() {
      if (b.build(j, input.text)) {
        part = 0;
        input.clear();
        refresh('${b.signs[j]} · ${projectStage[level + 1]} ! Votre quartier a changé.');
      } else {
        refresh('Votre solde ne suffit pas encore.');
      }
    }

    return [
      hero('${n.label} · ${projectStage[level]}', name, '${zones[b.zone]}  ·  $count commandes livrées'),
      if (level == 0) ...[
        field('Nom de votre enseigne', name: true),
        desc('Commencez avec un comptoir. Deux ventes permettent de lancer la prochaine étape dès que le budget est réuni.'),
      ] else ...[
        if (part == 0) ...[
          title('Commande de ${customer.label}', size: 18),
          prompt(projectProducts[j][order], projectAnswers[j][order]),
          cap('Servir · +${35 + level * 25} ₽'),
          for (final (i, p) in projectAnswers[j].indexed)
            action(
              p,
              () {
                final reward = b.serve(j, i);
                if (reward == 0) {
                  gloss = true;
                  refresh('La commande est différente. Réécoutez ${customer.label}.');
                  return;
                }
                gloss = false;
                refresh('Спасибо! +$reward ₽ · ${customer.label} a reçu sa commande.');
              },
              soft: true,
              icon: Icons.room_service_outlined,
            ),
          if (j == 0 && b.memo['credit'] != null) desc(b.memo['credit']!),
        ],
        action('Voir mon enseigne', () => Navigator.pop(context, Trip(b.zone, storefront: true)), soft: true, icon: Icons.storefront),
      ],
      if (level < 3) ...[
        title('${projectStage[level + 1]} · $gate ₽', size: 18),
        if (need > 0) desc('Encore $need commande(s) avant les travaux.'),
        if (b.balance < gate) desc('Encore ${gate - b.balance} ₽ à économiser.'),
        if (part == 0)
          action(
            level == 0 ? 'Négocier mon premier stock' : 'Préparer les travaux',
            need > 0 || b.balance < gate
                ? null
                : () {
                    part = 1;
                    variant = rng.nextInt(3);
                    gloss = false;
                    refresh();
                  },
            icon: Icons.handshake,
          )
        else ...[
          cap('Au téléphone avec le fournisseur'),
          desc('Demandez ${['un meilleur prix', 'deux cartons', 'une livraison demain'][variant]}.'),
          for (final (i, text) in ['Можно дешевле?', 'Я беру две коробки.', 'Доставьте завтра, пожалуйста.'].indexed)
            action(
              text,
              () {
                if (i == variant) {
                  part = 2;
                  refresh('Accord obtenu. Confirmez les travaux.');
                } else {
                  part = 1;
                  refresh('Essayez une autre formule.');
                }
                read(text);
              },
              soft: true,
              icon: Icons.phone_outlined,
            ),
          if (part == 2) action('Confirmer · −$gate ₽', invest, icon: Icons.construction),
        ],
      ] else
        desc('Votre maison de quartier est ouverte. Revenez servir vos clients quand vous voulez.'),
      action(
        'Voir mes trois projets',
        () {
          focus = -1;
          part = 0;
          input.clear();
          refresh();
        },
        soft: true,
        icon: Icons.dashboard_outlined,
      ),
    ];
  }

  void equip(int j) {
    final look = widget.prefs.look;
    switch (j) {
      case 0:
      case 1:
        b.memo['patch'] = j == 0 ? 'fox' : 'whale';
        look.backpack = true;
      case 2:
        look.outfit = Outfit.coat;
        look.scarf = 3;
      case 3:
        look.hasHat = true;
        look.hat = 1;
      case 4:
        look.backpack = true;
        look.bag = 3;
      case 5:
        look.outfit = Outfit.suit;
        look.jacket = 4;
    }
    b.save();
    unawaited(widget.prefs.save(b.store));
    refresh('Objet équipé · ${perks[j]}');
  }

  List<Widget> wardrobe() => [
    cap('À porter ou à collectionner'),
    for (final (i, p) in perks.indexed)
      line(
        p,
        [Icons.star, Icons.star, Icons.checkroom, Icons.sports_baseball, Icons.backpack, Icons.theater_comedy][i],
        b.collection.contains(i)
            ? () => equip(i)
            : i < 2
            ? () => go(b.animal.isEmpty ? 4 : 3, to: b.animal.isEmpty ? Neighbor.inga : Neighbor.zoya, open: Panel.activity)
            : () {
                if (!b.buy([0, 0, 240, 180, 290, 450][i])) {
                  refresh('Pas assez de roubles.');
                  return;
                }
                b.collection.add(i);
                equip(i);
              },
        sub: b.collection.contains(i)
            ? 'Équiper'
            : i < 2
            ? 'À broder avec Zoya'
            : 'Acheter et équiper · ${[0, 0, 240, 180, 290, 450][i]} ₽',
        trailing: i < 2 ? Image.asset('assets/games/${i == 0 ? 'fox' : 'whale'}.webp', width: 46) : null,
      ),
    if (b.patch.isNotEmpty)
      action('Retirer l’écusson', () {
        b.memo.remove('patch');
        b.save();
        refresh();
      }, soft: true),
    desc('Les objets restent dans la collection. Le vestiaire habituel reste disponible dans les réglages.'),
  ];
  List<Widget> album() => [
    hero(
      'Moscou · ${b.rank}',
      '${b.friends.length} rencontres',
      '${b.done.length} histoires · ${b.collection.length} objets · ${b.recall.length} phrases pratiquées',
    ),
    if (b.memo['sky'] case final id?) ...[
      _Sky(id, river: true, patch: b.memo['nightPatch']),
      title(id == 'fox' ? 'Le renard de la Moskova' : 'La baleine de la Moskova', size: 18),
      desc(b.memo['recallSky'] ?? 'Ma croisière avec Inga et Marina.'),
    ],
    if (b.memo['ending'] case final end?) line('À l’affiche · Iskra', Icons.local_movies_outlined, () => go(0, inside: true), sub: end),
    if (b.portrait != null)
      ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Image.memory(b.portrait!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
      ),
    if (b.memo['jingle'] case final tune?) line('Mon morceau', Icons.music_note, () => playSong(tune), sub: b.memo['band'] ?? 'Moscou'),
    if (b.memo['photo'] case final photo?) line('Photo avec Alina', Icons.photo_camera, () => go(1, to: Neighbor.alina), sub: photo),
    if (b.memo['tile'] case final tile?) line('Ma contribution à la fresque', Icons.palette, () => go(6), sub: tile),
    for (final i in b.events) line(eventTitles[i], Icons.celebration_outlined, () => go(i), sub: 'Avec ${eventHosts[i].label}'),
    if (b.reviews.isNotEmpty) ...[
      title('Vous vous souvenez ?', size: 17),
      for (final a in b.reviews.take(4))
        line(a.title, Icons.lightbulb_outline, () {
          selected = a;
          open(Panel.review);
        }, sub: 'Retrouver une phrase sans rejouer la mission'),
    ],
    title('Mes voisins', size: 18),
    if (b.friends.isEmpty) desc('Une première conversation suffit pour faire connaissance.'),
    for (final n in Neighbor.values.where((v) => b.bond(v) > 0))
      line(
        n.label,
        Icons.favorite_outline,
        () => go(n.district, to: n),
        sub: '${b.friendship(n)} · ${b.bond(n)} échanges\n${b.memo['visit${n.slot}'] ?? n.profile.bio}',
      ),
    if (b.done.isNotEmpty) title('Derniers acquis', size: 18),
    for (final id in b.done.toList().reversed.take(12))
      line(adventures[id - 1].correct, Icons.done_all, () {
        selected = adventures[id - 1];
        open(Panel.review);
      }, sub: '${adventures[id - 1].ru}\n${['Découverte', 'Avec aide', 'En autonomie', 'Réutilisée'][b.recall[id] ?? 0]}'),
  ];
}
