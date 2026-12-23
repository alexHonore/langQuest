part of 'journal.dart';

extension _Commerce on _Journal {
  Widget projectCard(int j, {bool details = false}) {
    final level = b.shops[j], served = b.shifts[j + 1] ?? 0;
    final gate = level == 3 ? 0 : projectCost[level];
    final need = level * 2 - served;
    final locked = b.placeLock(projectZones[j]);
    final Color tint = const [Color(0xff076357), Color(0xff994929), Color(0xff483083)][j];
    final status = locked != null
        ? 'Quartier verrouillé'
        : level == 3
        ? 'Projet achevé'
        : need > 0
        ? 'Encore ${count(need, 'commande')}'
        : gate > b.balance
        ? 'Il manque ${gate - b.balance} ₽'
        : level == 0
        ? 'Achat possible'
        : 'Travaux possibles';
    final good = locked == null && (level == 3 || (need <= 0 && b.balance >= gate));
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: details
            ? null
            : () {
                focus = j;
                variant = part = 0;
                input.clear();
                if (scroll.hasClients) scroll.jumpTo(0);
                refresh();
              },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: tint,
              child: Row(
                children: [
                  SizedBox(
                    width: 105,
                    height: 104,
                    child: CustomPaint(
                      painter: _ShopIllustration(j, level),
                      child: Align(
                        alignment: const Alignment(0, .1),
                        child: Icon([Icons.local_cafe_rounded, Icons.palette_rounded, Icons.mic_rounded][j], size: 29, color: const Color(0xffffdd8c)),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 14, 14, 14),
                      child: stack([
                        Text(
                          zones[projectZones[j]],
                          style: const TextStyle(fontSize: 13, color: Color(0xffffe3ac), fontWeight: FontWeight.w700),
                        ),
                        Text(w(b.signs[j]), style: displayStyle(size: 19, color: Colors.white)),
                        Text('${projectStage[level]} · $level/3', style: const TextStyle(color: Colors.white, fontSize: 13)),
                      ], gap: 4),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: stack([
                if (level < 3)
                  Row(
                    children: [
                      Expanded(child: title(projectStage[level + 1], size: 16)),
                      title('$gate ₽', size: 17),
                    ],
                  ),
                if (level < 3)
                  ExcludeSemantics(
                    child: LinearProgressIndicator(
                      value: math.min(1, b.balance / gate),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(4),
                      color: good ? _teal : const Color(0xffd49022),
                      backgroundColor: const Color(0xffefedf6),
                    ),
                  ),
                Row(
                  children: [
                    Icon(
                      good
                          ? Icons.check_circle
                          : locked != null
                          ? Icons.lock_outline
                          : Icons.hourglass_bottom,
                      size: 18,
                      color: good ? _teal : _text,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        w(status),
                        style: TextStyle(fontWeight: FontWeight.w700, color: good ? _teal : _text),
                      ),
                    ),
                    if (!details) const Icon(Icons.chevron_right, color: _text),
                  ],
                ),
                if (locked != null) desc(locked) else if (level > 0) desc('${count(served, 'commande')} · +${35 + level * 25} ₽ par vente'),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> projects() {
    if (focus < 0) {
      return [
        title('Vos commerces', size: 21),
        desc('En poche ${b.balance}\u00a0₽  ·  Épargne ${b.savings}\u00a0₽'),
        for (int i = 0; i < 3; i++) projectCard(i),
        desc('Chaque vente finance vos travaux. Pas de loyer, de dette ou de délai. Votre enseigne apparaît dans le quartier.'),
      ];
    }
    final j = focus, n = partners[j], level = b.shops[j], count = b.shifts[j + 1] ?? 0;

    if (b.zone != projectZones[j]) {
      return [
        projectCard(j, details: true),
        if (b.placeLock(projectZones[j]) == null) action('Prendre le tram gratuit', () => go(projectZones[j], open: Panel.projects), icon: Icons.tram),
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
        retry('Votre solde ne suffit pas encore.');
      }
    }

    return [
      projectCard(j, details: true),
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
                  retry('La commande est différente. Réécoutez ${customer.label}.');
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
        if (need > 0) desc('Encore $need commande${need > 1 ? 's' : ''} avant les travaux.'),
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
          cap('Chez le fournisseur'),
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
                  retry('Essayez une autre formule.');
                }
                read(text);
              },
              soft: true,
              icon: Icons.chat_bubble_outline,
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

  /// Whether the avatar is wearing [j] now.
  bool equipped(int j) {
    final look = widget.prefs.look;
    return switch (j) {
      0 => look.backpack && b.patch == 'fox',
      1 => look.backpack && b.patch == 'whale',
      2 => look.outfit == Outfit.coat && look.scarf == 3,
      3 => look.hasHat && look.hat == 1,
      4 => look.backpack && look.bag == 3,
      5 => look.outfit == Outfit.suit && look.jacket == 4,
      _ => false,
    };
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
            ? (equipped(i) ? null : () => equip(i))
            : i < 2
            ? () => go(b.animal.isEmpty ? 4 : 3, to: b.animal.isEmpty ? Neighbor.inga : Neighbor.zoya, open: Panel.activity)
            : null,
        sub: b.collection.contains(i)
            ? (equipped(i) ? 'Équipé' : 'Équiper')
            : i < 2
            ? 'À broder avec Zoya'
            : 'Marché de l’Horloge · ${vendors[i]!.label} · ${prices[i]} ₽',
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
      count(b.friends.length, 'rencontre'),
      '${count(b.done.length, 'histoire')} · ${count(b.collection.length, 'objet')} · ${b.recall.length} ${b.recall.length > 1 ? 'phrases pratiquées' : 'phrase pratiquée'}',
    ),
    if (b.memo['sky'] case final id?) ...[
      _Sky(id, river: true, patch: b.memo['nightPatch']),
      title(id == 'fox' ? 'Le renard de la Moskova' : 'La baleine de la Moskova', size: 18),
      desc(b.memo['recallSky'] ?? 'Ma croisière avec Inga et Marina.'),
    ],
    if (b.memo['ending'] case final end?) line('À l’affiche · Iskra', Icons.local_movies_outlined, () => go(0), sub: end),
    if (b.portrait != null)
      ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Image.memory(b.portrait!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
      ),
    if (b.memo['jingle'] case final tune?) line('Mon morceau', Icons.music_note, () => playSong(tune), sub: b.memo['band'] ?? 'Moscou'),
    if (b.memo['photo'] case final photo?) line('Photo avec Alina', Icons.photo_camera, () => go(1, to: Neighbor.alina), sub: photo),
    if (b.memo['tile'] case final tile?) line('Ma contribution à la fresque', Icons.palette, () => go(6), sub: tile),
    for (final i in b.parties) line(eventTitles[i], Icons.celebration_outlined, () => go(i), sub: 'Avec ${eventHosts[i].label}'),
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
        b.known(n) ? () => go(n.district, to: n) : null,
        sub: '${b.friendship(n)} · ${count(b.bond(n), 'échange')}\n${b.memo['visit${n.slot}'] ?? n.profile.bio}',
      ),
    if (b.done.isNotEmpty) title('Derniers acquis', size: 18),
    for (final id in b.done.toList().reversed.take(12))
      line(adventures[id - 1].correct, Icons.done_all, () {
        selected = adventures[id - 1];
        open(Panel.review);
      }, sub: '${adventures[id - 1].ru}\n${b.mastery(id)}'),
  ];
}

/// Vector storefront, with an extra lit window for each upgrade.
class _ShopIllustration extends CustomPainter {
  const _ShopIllustration(this.kind, this.level);
  final int kind, level;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    void block(double x, double y, double w, double h, int c, [double r = 3]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), paint..color = Color(c));
    }

    final accent = [0xffe76546, 0xff258e95, 0xffd3587b][kind];
    block(10, 88, 91, 7, 0x40341739);
    block(19, 29, 70, 58, 0xffffdea0);
    block(25, 34, 58, 39, 0xff282449);
    block(15, 69, 78, 7, 0xfffef0d8);
    for (int i = 0; i < 7; i++) {
      final x = 15.0 + i * 11;
      block(x, 18, 11, 22, i.isEven ? accent : 0xffffefd9, 5);
      block(x, 17, 11, 14, i.isEven ? accent : 0xffffefd9, 1);
    }
    block(14, 14, 80, 6, 0xfff7ac58);
    for (int i = 0; i < 3; i++) {
      block(30 + i * 17, 79, 14, 5, i < level ? 0xff209871 : 0xffc18a4a);
    }
    if (level == 3) {
      for (final x in [9.0, 93.0]) {
        block(x, 52, 6, 6, 0xffffdb65);
      }
    }
  }

  @override
  bool shouldRepaint(_ShopIllustration old) => old.kind != kind || old.level != level;
}
