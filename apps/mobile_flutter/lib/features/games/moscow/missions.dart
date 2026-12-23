part of 'journal.dart';

extension _Adventures on _Journal {
  Widget missionCard(Adventure a) {
    final lock = b.missionLock(a);
    final state =
        lock ??
        (b.active == a
            ? 'En cours · Étape ${math.min(b.step + 1, 3)}/3'
            : b.done.contains(a.id)
            ? 'Terminée'
            : b.paused.containsKey(a.id)
            ? 'En pause'
            : a.who.label);
    return line(
      a.title,
      lock != null
          ? Icons.lock_outline
          : a.arc >= 0
          ? Icons.movie_filter_outlined
          : Icons.explore_outlined,
      () {
        selected = a;
        open(Panel.detail);
      },
      sub: '$state · ${zones[a.zone]}\n${a.subtitle}',
      color: lock != null
          ? _text
          : b.done.contains(a.id)
          ? _teal
          : _main,
    );
  }

  List<Widget> browse() {
    // A level chip filters the catalogue only. Progress comes from play.
    int priority(Adventure a) => b.done.contains(a.id)
        ? 5
        : b.active == a
        ? 0
        : b.missionLock(a) != null
        ? 4
        : a.band != b.band
        ? 3
        : a.zone == b.zone
        ? 1
        : 2;
    final source = switch (filter) {
      1 => b.paused.keys.map((i) => adventures[i - 1]),
      2 => b.done.toList().reversed.map((i) => adventures[i - 1]),
      3 => adventures.where((a) => a.arc >= 0),
      _ => adventures,
    };
    final list = source
        .where(
          (a) =>
              (storyFilter < 0 || a.band == storyFilter) &&
              (area < 0 || area == a.zone) &&
              (category.isEmpty || category == a.kind) &&
              '${a.title} ${a.who.label} ${a.ru} ${a.fr} ${zones[a.zone]} ${a.subtitle}'.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    if (filter == 0) {
      final priorityById = {for (final a in list) a.id: priority(a)};
      list.sort((a, b) => (priorityById[a.id]! - priorityById[b.id]!) * 400 + a.id - b.id);
    }
    if (filter == 3) list.sort((a, b) => a.arc == b.arc ? a.episode - b.episode : a.arc - b.arc);
    return [
      chips(['Toutes', 'En pause', 'Terminées', 'Séries'], filter, (i) {
        filter = i;
        query = category = '';
        area = storyFilter = -1;
        limit = 16;
        input.clear();
        refresh();
      }),
      if (filter == 0) ...[
        cap(b.progress),
        if (b.band < 4) desc('8 missions différentes du niveau en cours ouvrent le suivant.'),
        chips(['Tout', ...bands], storyFilter + 1, (i) {
          storyFilter = i - 1;
          limit = 16;
          refresh();
        }),
      ],
      if (filter == 0 || filter == 3) ...[
        field(
          'Titre, personnage, russe ou français…',
          onChanged: (s) {
            query = s;
            refresh();
          },
        ),
        Wrap(
          spacing: 8,
          runSpacing: 5,
          children: [
            PopupMenuButton<int>(
              initialValue: area,
              onSelected: (i) {
                area = i;
                refresh();
              },
              itemBuilder: (_) => [
                for (final (i, n) in ['Partout', ...zones].indexed) PopupMenuItem(value: i - 1, child: Text(n)),
              ],
              child: Chip(label: Text(area < 0 ? 'Quartier' : zones[area]), avatar: const Icon(Icons.map_outlined)),
            ),
            PopupMenuButton<String>(
              initialValue: category,
              onSelected: (i) {
                category = i;
                refresh();
              },
              itemBuilder: (_) => [
                for (final k in ['', ...modes.keys]) PopupMenuItem(value: k, child: Text(modes[k] ?? 'Tout')),
              ],
              child: Chip(label: Text(modes[category] ?? 'Activité'), avatar: const Icon(Icons.tune)),
            ),
          ],
        ),
      ],
      cap(count(list.length, 'histoire')),
      if (list.isEmpty)
        desc(
          [
            'Essayez une autre sélection ou un autre niveau.',
            'Vous pouvez interrompre une histoire à tout moment.',
            'Votre première histoire terminée apparaîtra ici.',
            'Aucune série à proposer dans cette sélection.',
          ][filter],
        ),
      for (final a in list.take(limit)) missionCard(a),
      if (list.length > limit)
        action('Voir plus · ${list.length - limit}', () {
          limit += 16;
          refresh();
        }, soft: true),
    ];
  }

  bool at(Neighbor n) => world.people[n] != null && world.reachable(n);
  List<Widget> detail() {
    final a = selected!, active = b.active == a, done = b.done.contains(a.id);
    final here = world.zone == a.zone && !world.inside;
    final near = here && at(a.who);
    final chapters = adventures.where((m) => m.arc == a.arc && m.episode == a.episode - 1);
    final prev = chapters.firstOrNull;
    final step = active ? b.step : b.paused[a.id] ?? 0;
    return [
      hero(
        a.subtitle,
        a.title,
        '${a.who.label} · ${zones[a.zone]}\n${done ? 'Rejouer pour le plaisir · solde et choix conservés' : '+${a.reward} ₽  ·  +${30 + a.band * 10} XP${missionGifts[a.id] == null ? '' : '  ·  ${perks[missionGifts[a.id]!]}'}'}',
      ),
      if (a.arc >= 0 && prev != null && !active) box([cap('Auparavant · ${prev.title}'), desc(prev.fr)]),
      if (b.missionLock(a) case final reason?) ...[
        line('Mission verrouillée', Icons.lock_outline, null, sub: reason),
        action('Retour aux missions', () => open(Panel.missions), soft: true),
      ] else if (!active) ...[
        desc(
          'Écoutez ${a.who.label} et décidez comment réagir. ${a.collect
              ? 'Retrouvez l’objet et rapportez-le.'
              : a.follow
              ? 'Suivez votre guide sur place.'
              : 'Relevez le défi du quartier.'}',
        ),
        if (b.active != null) desc(b.replay ? 'La mission rejouée s’arrêtera : une partie rejouée n’est pas gardée.' : 'L’histoire en cours sera mise en pause.'),
        action(
          done
              ? 'Rejouer'
              : b.paused.containsKey(a.id)
              ? 'Reprendre'
              : 'Accepter',
          () {
            b.start(a, replaying: done);
            if (!here || !world.people.containsKey(a.who)) {
              go(a.zone);
              return;
            }
            open(Panel.detail);
          },
          icon: Icons.play_arrow_rounded,
        ),
      ] else ...[
        cap('Étape ${math.min(step + 1, 3)} sur 3'),
        if (!here || !world.people.containsKey(a.who))
          action('Aller à ${zones[a.zone]}', () => go(a.zone), icon: Icons.tram_rounded)
        else if (step == 0 && near)
          action('Écouter ${a.who.label}', () => open(Panel.clue), icon: Icons.hearing)
        else if (step == 1) ...[
          desc(a.follow ? 'Suivez ${a.who.label}. Votre guide vous attend si vous prenez du retard.' : a.action),
          action('Retour au quartier', back),
        ] else if (step == 2 && near)
          action('Répondre à ${a.who.label}', () => open(Panel.play), icon: Icons.forum_outlined)
        else if (step == 3)
          action('Terminer la mission', () => complete(), icon: Icons.check)
        else if (!b.known(a.who))
          action('Chercher ${a.who.label} à pied', back, icon: Icons.directions_walk)
        else
          action('Retrouver ${a.who.label}', () => go(a.zone, to: a.who), icon: Icons.near_me),
        action(
          b.replay ? 'Arrêter de rejouer' : 'Mettre en pause',
          () {
            final again = b.replay;
            b.pause();
            widget.announce?.call(again ? '« ${a.title} » : partie rejouée arrêtée.' : '« ${a.title} » est en pause. Reprenez-la dans Carnet, Missions.');
            back();
          },
          soft: true,
          icon: b.replay ? Icons.stop_rounded : Icons.pause_rounded,
        ),
      ],
      if (a.arc >= 0) ...[
        title(arcs[a.arc], size: 16),
        for (final x in (adventures.where((m) => m.arc == a.arc).toList()..sort((a, b) => a.episode - b.episode)))
          if (x != a && !b.done.contains(x.id))
            line('${x.episode}. ${x.title}', b.missionLock(x) == null ? Icons.play_circle_outline : Icons.lock_outline, () {
              selected = x;
              open(Panel.detail);
            }, sub: b.missionLock(x) ?? '${bands[x.band]} · ${x.who.label}'),
      ],
    ];
  }

  List<Widget> clue() {
    final a = selected!;
    void decide(String answer) {
      if (answer != a.correct) {
        b.assisted = true;
        gloss = true;
        retry('Écoutez à nouveau et vérifiez le sens de la phrase.');
        return;
      }
      b.advance();
      back();
    }

    return [
      cap('${a.who.label}  ·  ${a.title}'),
      prompt(a.ru, a.fr, reveal: widget.prefs.level == 1),
      title('Que faire ?', size: 18),
      for (final v in swap ? [a.correct, a.wrong] : [a.wrong, a.correct]) action(v, () => decide(v), soft: true, icon: Icons.touch_app_outlined),
    ];
  }

  void setupWords(Adventure a) {
    final words = missionWords(a.ru);
    final int length = widget.prefs.level == 1 ? 1 : (words.length / 7).ceil().clamp(1, 20);
    pieces = [for (int i = 0; i < words.length; i += length) words.sublist(i, math.min(words.length, i + length)).join(' ')];
    shuffled = List.generate(pieces.length, (i) => i)..shuffle(rng);
    if (shuffled.length > 1 && shuffled.indexed.every((p) => p.$1 == p.$2)) shuffled.add(shuffled.removeAt(0));
  }

  // Preserve the complete mission goal, but introduce just one word at a
  // time. An error only retries the current word, including in typing mode.
  Widget firstSentence(Adventure a, VoidCallback ok) {
    final index = picks.length;
    final done = index == pieces.length;
    final word = done ? '' : pieces[index];
    final other = shuffled.where((i) => spokenWords(pieces[i]) != spokenWords(word)).firstOrNull;
    final options = [word, if (other != null) pieces[other]];
    void attempt(String value) {
      if (index != picks.length || done) return;
      if (!sameWords(value, word) && !sameWords(value, romanize(word))) {
        if (page == Panel.play) b.assisted = true;
        retry('Encore une fois !');
        return;
      }
      if (page == Panel.play) b.assisted = true;
      picks.add(index);
      input.clear();
      if (picks.length == pieces.length) FocusScope.of(context).unfocus();
      refresh();
    }

    return stack([
      title(a.fr, size: 17),
      if (done) ...[
        prompt(a.ru, a.fr, reveal: true),
        action('Valider', ok, icon: Icons.check),
      ] else ...[
        cap('Mot ${index + 1} sur ${pieces.length}'),
        LinearProgressIndicator(value: index / pieces.length),
        box([title(word, size: 22), if (widget.prefs.latin) desc(romanize(word))]),
        if (variant == 0)
          for (final s in index.isEven == swap ? options : options.reversed) action(s, () => attempt(s), soft: true, icon: Icons.touch_app_outlined)
        else ...[field('Un mot en russe ou en latin', done: () => attempt(input.text)), action('Valider ce mot', () => attempt(input.text), icon: Icons.check)],
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton(
              onPressed: () {
                variant = 1 - variant;
                input.clear();
                refresh();
              },
              child: Text(variant == 0 ? 'Écrire' : 'Mots'),
            ),
            if (page == Panel.play)
              TextButton.icon(
                // Speaking goes on from the word reached here.
                onPressed: () => go(a.zone, to: a.who, practice: cityPhrase(a.ru, a.fr), done: picks.length),
                icon: const Icon(Icons.mic),
                label: const Text('Parler'),
              ),
          ],
        ),
      ],
    ]);
  }

  Widget sentence(Adventure a, VoidCallback ok) {
    if (widget.prefs.level == 1) return firstSentence(a, ok);
    void verify(String answer) {
      if (sameWords(answer, a.ru) || sameWords(answer, romanize(a.ru))) {
        ok();
        return;
      }
      b.assisted = true;
      gloss = true;
      picks.clear();
      retry('Presque ! Comparez avec le modèle et réessayez.');
    }

    return stack([
      title(a.fr, size: 17),
      if (gloss) prompt(a.ru, a.fr, reveal: true),
      if (variant == 0) ...[
        box([
          Text(picks.isEmpty ? 'Replacez les mots dans l’ordre.' : picks.map((i) => pieces[i]).join(' '), style: const TextStyle(color: ink, fontSize: 17)),
        ]),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final i in shuffled)
              OutlinedButton(
                onPressed: picks.contains(i)
                    ? null
                    : () {
                        picks.add(i);
                        refresh();
                      },
                child: Text(pieces[i], style: const TextStyle(fontSize: 16)),
              ),
          ],
        ),
        if (picks.isNotEmpty)
          TextButton(
            onPressed: () {
              picks.removeLast();
              refresh();
            },
            child: const Text('Annuler le dernier mot'),
          ),
      ] else
        field('En russe ou en lettres latines', done: () => verify(input.text)),
      action(
        'Valider',
        variant == 0 && picks.length != pieces.length ? null : () => verify(variant == 0 ? picks.map((i) => pieces[i]).join(' ') : input.text),
        icon: Icons.check,
      ),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton(
            onPressed: () {
              b.assisted = true;
              gloss = true;
              read(a.ru);
            },
            child: const Text('Indice'),
          ),
          TextButton(
            onPressed: () {
              variant = 1 - variant;
              refresh();
            },
            child: Text(variant == 0 ? 'Écrire' : 'Mots'),
          ),
          if (page == Panel.play)
            TextButton.icon(
              onPressed: () => go(a.zone, to: a.who, practice: cityPhrase(a.ru, a.fr)),
              icon: const Icon(Icons.mic),
              label: const Text('Parler'),
            ),
        ],
      ),
    ]);
  }

  List<Widget> play() {
    final a = selected!;
    void next() {
      if (scroll.hasClients) scroll.jumpTo(0);
      input.clear();
      part = 1;
      picks.clear();
      variant = 0;
      gloss = false;
      refresh();
    }

    if (part == 1) {
      return [
        cap('${a.who.label} · Dernier échange'),
        sentence(a, () {
          b.assisted |= variant == 0;
          b.advance();
          complete();
        }),
      ];
    }
    final scene = encounter(a, next);
    if (scene != null) return scene;
    if (a.kind == 'P' || a.kind == 'S' || a.kind == 'T' || a.kind == 'M') {
      final options = switch (a.kind) {
        'P' => ['тихо', 'громко', 'пауза'],
        'S' => ['влево', 'вправо', 'прыжок'],
        'T' => ['налево', 'прямо', 'направо'],
        _ => ['синий', 'жёлтый', 'красный'],
      };
      final targets = switch (a.kind) {
        'P' => ['Doucement', 'Fort', 'Silence'],
        'S' => ['Gauche', 'Droite', 'Saut'],
        'T' => ['←', '↑', '→'],
        _ => ['🔵', '🟡', '🔴'],
      };
      final seq = a.id == 170 ? [1, 0] : List.generate(3 + a.band, (i) => (a.id * 13 + i * i + a.id * i + i ~/ 2) % 3);
      return [
        cap(a.title),
        title(switch (a.kind) {
          'P' => 'Répétez le rythme',
          'T' => 'Programmez le trajet',
          'S' => 'Imitez les mouvements',
          _ => 'Composez la frise',
        }, size: 18),
        box([
          Text(
            seq.map((i) => options[i]).join('  ·  '),
            style: const TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          if (gloss) desc(seq.map((i) => targets[i]).join('  ·  ')),
          LinearProgressIndicator(value: picks.length / seq.length),
        ]),
        for (final (i, v) in targets.indexed)
          action(
            v,
            () {
              if (i != seq[picks.length]) {
                picks.clear();
                gloss = true;
                retry('Recommencez la suite.');
                return;
              }
              picks.add(i);
              if (picks.length == seq.length) {
                next();
              } else {
                refresh();
              }
            },
            soft: true,
            icon: Icons.touch_app_outlined,
          ),
      ];
    }
    if (a.kind == 'B') {
      final price = 20 + (a.id % 9) * 5, qty = 1 + a.id % 4;
      return [
        cap(a.title),
        title('À la caisse', size: 18),
        desc('Exercice de vente · votre portefeuille reste intact.'),
        prompt('${['Одна штука', 'Две штуки', 'Три штуки', 'Четыре штуки'][qty - 1]} · $price ₽', 'Quantité $qty au prix unitaire de $price ₽'),
        for (final v in [0, 1, 2])
          action('${price * qty + ((v + a.id) % 3 - 1) * 5} ₽', () {
            if ((v + a.id) % 3 == 1) {
              next();
            } else {
              gloss = true;
              retry('Vérifiez la quantité.');
            }
          }, soft: true),
      ];
    }
    if (a.kind == 'H') {
      return [
        title('Remettre l’indice', size: 19),
        desc('À qui remettre cet objet ?'),
        for (final n in Neighbor.values.where((n) => n.district == a.zone || n == a.who))
          line(n.label, Icons.person_outline, () {
            if (n == a.who) {
              next();
            } else {
              retry('Cet indice intéresse ${a.who.label}.');
            }
          }, sub: n.profile.job),
      ];
    }
    if (a.kind == 'L') {
      final variants = [a, adventures[(a.id - 1 + 1) % 360], adventures[(a.id - 1 + 2) % 360]]..sort((x, y) => (x.id * 67 % 137).compareTo(y.id * 67 % 137));
      return [
        cap('Écoute · ${a.title}'),
        action('Écouter l’indice', () => read(a.ru), icon: Icons.volume_up),
        if (gloss) desc(a.ru),
        for (final v in variants)
          line(v.fr, Icons.hearing, () {
            if (v == a) {
              next();
            } else {
              gloss = true;
              retry('Écoutez la différence.');
            }
          }),
        TextButton(
          onPressed: () {
            gloss = true;
            refresh();
          },
          child: const Text('Afficher le texte'),
        ),
      ];
    }
    return [
      cap(a.title),
      prompt(a.ru, a.fr, reveal: widget.prefs.level == 1),
      desc('Comment poursuivrez-vous cette rencontre ?'),
      line(widget.prefs.level == 1 ? 'Ещё!' : 'Расскажите ещё.', Icons.forum, () {
        if (!b.replay) b.memo['talk${a.id}'] = 'Curiosité';
        next();
      }, sub: 'Inviter ${a.who.label} à raconter la suite.'),
      line(widget.prefs.level == 1 ? 'Спасибо!' : 'Спасибо за помощь!', Icons.handshake, () {
        if (!b.replay) b.memo['talk${a.id}'] = 'Gratitude';
        next();
      }, sub: 'Remercier et conclure.'),
    ];
  }

  /// Closes the running mission and keeps what it gave for the closing
  /// screen. False while the film still needs its ending chosen.
  bool settle([String? ending]) {
    final a = selected!;
    if (a.id == 129 && ending == null && !b.replay) return false;
    final prior = b.band, before = b.xp;
    final item = missionGifts[a.id];
    final owned = item != null && b.collection.contains(item);
    // What was closed before: a district or a door a mission opens used to
    // open without a word.
    final closed = [
      for (int z = 0; z < zones.length; z++)
        if (b.placeLock(z) != null) z,
    ];
    final shut = [
      for (int z = 0; z < zones.length; z++)
        if (b.doorLock(z) != null) z,
    ];
    final rubles = b.finish(ending: ending);
    final first = b.xp > before;
    final follow = adventures.where((m) => m.arc == a.arc && a.arc >= 0 && m.episode == a.episode + 1 && !b.done.contains(m.id)).firstOrNull;
    outcome = (
      story: a,
      rubles: rubles,
      points: b.xp - before,
      level: b.band > prior,
      next: follow != null && b.missionLock(follow) == null ? follow : b.suggestions.firstOrNull,
      item: first ? item : null,
      refund: first && owned ? prices[item] : 0,
      opened: [
        for (final z in closed)
          if (b.placeLock(z) == null) zones[z],
        for (final z in shut)
          if (b.doorLock(z) == null && b.placeLock(z) == null) venues[z],
      ],
    );
    return true;
  }

  // A mission used to end on the notebook menu, with its reward in one thin
  // line above eleven rows of text. Give the ending a screen of its own.
  void complete([String? ending]) => open(settle(ending) ? Panel.reward : Panel.ending);

  Widget gain(String text, IconData icon, Color back, Color front) => DecoratedBox(
    decoration: BoxDecoration(color: back, borderRadius: BorderRadius.circular(30)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: front),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: front),
          ),
        ],
      ),
    ),
  );

  List<Widget> finale() {
    final o = outcome;
    if (o == null) return home();
    final a = o.story, replayed = o.rubles == 0 && o.points == 0;
    final top = b.band == bands.length - 1;
    return [
      Row(
        children: [
          const MeloWidget(state: MeloState.celebrate, size: 76),
          const SizedBox(width: 6),
          Expanded(
            child: stack([
              cap(replayed ? 'Rejouée pour le plaisir' : 'Bravo !'),
              title(a.title, size: 22),
              desc('${a.who.label} · ${zones[a.zone]}'),
            ], gap: 3),
          ),
        ],
      ),
      if (!replayed)
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            gain('+${o.rubles} ₽', Icons.payments_outlined, const Color(0xffffe3a3), const Color(0xff764505)),
            gain('+${o.points} XP', Icons.bolt_rounded, const Color(0xffe7e3fc), _main),
            if (o.level) gain('Niveau ${bands[b.band]}', Icons.emoji_events_rounded, const Color(0xffd5f5e8), const Color(0xff075947)),
            if (o.item case final item?)
              gain(
                o.refund > 0 ? '${perks[item]} · déjà à vous, +${o.refund} ₽' : perks[item],
                Icons.card_giftcard_rounded,
                const Color(0xffffe3a3),
                const Color(0xff764505),
              ),
            for (final place in o.opened) gain('Ouvert · $place', Icons.lock_open_rounded, const Color(0xffd5f5e8), const Color(0xff075947)),
          ],
        ),
      if (!replayed)
        box([
          cap(o.level ? 'Niveau ${bands[b.band]} débloqué !' : b.progress),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: top ? b.levelCount / 72 : b.levelCount / CityBook.threshold,
              minHeight: 8,
              color: const Color(0xff35c98a),
              backgroundColor: const Color(0xffe8e6ee),
            ),
          ),
        ]),
      cap('Votre phrase'),
      prompt(a.ru, a.fr, reveal: true),
      action('Continuer la balade', back, icon: Icons.directions_walk_rounded),
      if (o.next case final next?) ...[cap(next.arc >= 0 && next.arc == a.arc ? 'La suite' : 'Ensuite'), missionCard(next)],
    ];
  }

  List<Widget> ending() => [
    title('Comment se termine le film ?'),
    for (final s in ['Témoignages des voisins', 'Nouvelle scène avec les habitants', 'Séance privée'])
      action(s, () => complete(s), soft: true, icon: Icons.movie),
  ];
  List<Widget> review() {
    final a = selected!;
    return [
      cap('Nouvelle rencontre · ${a.who.label}'),
      sentence(a, () {
        b.learn(a, independent: widget.prefs.level != 1 && variant == 1 && !gloss);
        final days = (b.due[a.id] ?? b.day + 1) - b.day;
        open(Panel.album, feedback: 'Bien joué ! Cette phrase reviendra ${days <= 1 ? 'demain' : 'dans $days jours'}.');
      }),
    ];
  }
}
